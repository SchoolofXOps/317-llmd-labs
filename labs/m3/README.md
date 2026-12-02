# labs/m3: model servers and the plain-Service baseline

| Path | What it is |
|---|---|
| `client/loadclient.yaml` | A sleeping pod (`python:3.12-slim`, pinned) that sends traffic from inside the cluster. Lab-only. |
| `client/spread.py` | The measuring program. Standard library only. Runs in the pod. |
| `spread.sh` | Wrapper: finds the pod IPs, runs `spread.py` in `loadclient`, saves JSON to `results/`. |
| `results/*.json` | Your baseline. Written by you, kept after the teardown, compared against by M6. |
| `checks.json`, `teardown.checks.json`, `deep-dive.checks.json` | Run with `bash labs/verify m3 [teardown\|deep-dive]`. |
| `deep-dive/` | Helpers and a reference list for the Deep Dive. |

## Calling the client again (M6 and later)

Run from the repository root, with the `loadclient` pod applied (`kubectl --context kind-opsmate apply -f labs/m3/client/loadclient.yaml`).

```bash
bash labs/m3/spread.sh <label> [options]
```

| Option | Default | Meaning |
|---|---|---|
| `--url` | `http://sim:8000` | Target, a Service name inside the cluster. Use the gateway Service in M6. |
| `--requests` | 60 | Total requests. |
| `--workers` | 6 | Concurrent client threads. |
| `--conn` | `new` | `new` = fresh TCP connection per request. `keepalive` = each worker reuses one. |
| `--long-fraction` | 0.2 | Share of requests that ask for many output tokens. |
| `--short-tokens`, `--long-tokens` | 8, 120 | `max_tokens` of a short and a long request. |
| `--seed` | 7 | Fixes WHICH requests are long. Where each lands is not seeded. |

The JSON has, per pod, `requests` (from the `X-Inference-Pod` header), `long_requests` (how many of them were long) and `generation_tokens` (the pod's own metric, after minus before), plus `pods_used`, `requests_max_over_mean`, `tokens_max_over_mean`. Latencies are named `..._SIMULATED`.
To compare runs: `jq -r '[.label,.conn,.pods_used,.requests_max_over_mean,.tokens_max_over_mean]|@tsv' labs/m3/results/*.json`.
