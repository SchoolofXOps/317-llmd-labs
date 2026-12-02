# Router X-Ray

A live view of your own `opsmate` cluster. It reads the router's log, the Gateway, the InferencePool and the sim pods, and draws what it finds. It only reads: it cannot send a request or change the cluster. You create the traffic with the lab commands (`bash labs/m5/ask.sh my-test-1`).

| View | Module | What it shows |
|---|---|---|
| **Picks** | M5 | Recent requests (ID, time, chosen pod), a count per pod, and the state of the gateway, route, pool, router and sim pods. |
| **Scores** | M6 | One routing decision: candidates before and after the filter, each scorer's raw score, its weight, score x weight, each total, the chosen pod, the active policy, and every pod's live waiting and running counts (marked "now"). |

Later modules add their own views to this same page.

## Run it

From the root of your labs clone, in a second terminal:

```bash
bash labs/tools/router-xray/start.sh            # then open http://localhost:8765/
bash labs/tools/router-xray/start.sh --port 8766   # if 8765 is taken
```

Stop it with Ctrl-C. It stops its own `kubectl` calls and leaves nothing running.

You need Python 3.9 or newer (the tool uses only the standard library) and `kubectl`. The unit tests pass on Python 3.9, 3.10, 3.12, 3.13 and 3.14, and the server ran against the real cluster on 3.9 and 3.13. Nothing else in the course depends on it.

**Close it during measured comparison runs.** While a page is open the tool reads the cluster every two seconds (see "What it costs"). With no page open it does nothing.

## What to look for

- **Picks:** the chosen pod here is the one in the router's log. It should equal the `X-Inference-Pod` header that `ask.sh` prints. The counts cover the most recent decisions in the log, not a lifetime total.
- **Scores:** the weights are read from the ConfigMap the running router mounts (the file named by its `--config-file` flag), never typed into the page. A line under the table says whether those weights, applied to the raw scores, reproduce the router's own totals. If they do not, the router may have loaded a different config: it reads its config file only at start-up.
- **Ties:** if the highest totals are equal, the page says so. `max-score-picker` rotates through tied pods, so the pod it chose then says nothing about the scores.
- **The "now" column** comes from each sim pod's `/metrics`, read through the Kubernetes API. It is the pool at this moment, not at the moment the router decided.
- **`no data`** means the value is not in the log (the log rotates, and under heavy load it may not hold every decision). The page never fills a gap or interpolates a score.
- Any latency in this course is simulated by the sim pods. The page shows none.

## States it shows

The kube-context `kind-opsmate` missing (start.sh refuses to start; it never falls back to your current context), cluster not reachable, Gateway API types not installed, router scaled to 0, router starting or restarting (for example after a policy switch), an old router pod still shutting down, sim pods being replaced, log verbosity below 4, and the tool server itself not answering. The page retries on its own and shows the live state again when the cluster is back.

## How it works

`server.py` is a small local web server. It does three things:

1. Serves one page, `index.html` (all CSS and JavaScript inline, no CDN, no fonts, no build step).
2. Answers `GET /api/snapshot` by running a fixed set of read-only `kubectl` commands: `get` for the Gateway, route, pool, Deployments, Pods and ConfigMaps; `logs` for the router pod; and `get --raw` for a sim pod's `/metrics` through the API server's pod proxy. Every command carries `--context kind-opsmate`. Results are cached for two to four seconds.
3. Parses the router's log (`xray_parse.py`): each line is parsed on its own, so a half line at the start of a rotated log is skipped. Lines are grouped by the router's own request ID, so interleaved requests stay separate.

Why a local server and not `kubectl port-forward`: a port-forward to a Service reaches one pod, so it cannot give per-pod data. The pod proxy can.

### Security

- Listens on `127.0.0.1` only. Rejects any request whose `Host` header is not `localhost` or `127.0.0.1` (blocks DNS rebinding), and any request marked cross-site.
- Answers only `GET` (and `HEAD`); `POST`, `PUT`, `DELETE`, `PATCH` and `OPTIONS` get `405`. No CORS headers are sent.
- Runs no shell and takes no command text from the page. The only values that reach a command line are pod names that the server read from the cluster itself and checked against a strict name pattern.
- The page draws cluster data with `textContent`, never `innerHTML`. A Content-Security-Policy header blocks any external request.
- It does not read Secrets, does not send tokens, the kubeconfig path or your current context name to the page, and shows only a short category for a failed call (for example "cluster not reachable"), not the raw error text.

## What it costs

Measured on one laptop, with a page on the Scores view, an idle router, three sim pods, over 60 seconds: 78 `kubectl` calls (39 of them reading sim metrics), about 6.6 seconds of total `kubectl` wall time, about 0.75 MB of router log read, server CPU 0.19 s, server memory about 18 MB. The log reads are larger than they need to be because `kubectl logs --since-time` works to one-second granularity, so the last second of lines is read again on each poll. With no page open, the tool made no calls.

A latency comparison (120 sequential requests with the tool idle, 120 with a page open, simulated first-token time 200 ms) gave a mean of 274 ms and 277 ms. That is within the noise of the measurement, but not proof of no effect, so the advice stands: close the tool during measured runs.

## Add a view

A view is one object in the `VIEWS` list in `index.html`: `{ id, label, module, query, build(root), update(snapshot) }`. `build` creates the panel once; `update` receives the latest snapshot every two seconds and redraws only when its data changed. A new view that needs more cluster data adds a field to `Engine.snapshot` in `server.py` (still read-only, still a fixed command). Add tests for any new log parsing to `planning/live-tool-tests/` first.

## Troubleshooting

- **"cannot listen on 127.0.0.1:8765"**: something else uses the port. Use `--port`.
- **Nothing appears in Picks**: the router must run with log verbosity 4 (the lab's values set it), and a request must go through the gateway. The tool does not create traffic.
- **The Scores table says the weights do not reproduce the totals**: the router may be running a config older than the ConfigMap. Switch policy again (this restarts the router) and send a new request.
- **A decision is missing**: the router's log keeps only its latest part. Read decisions soon after you create them.
