# OpsMate operator report

Prepared by: the course author (reference run)        Date: 2026-12-05        Cluster: kind `opsmate`, simulated model servers

## Summary
In the simulated conditions of this cluster (three simulated model servers, one kind node with 4 CPUs), the approximate prefix routing policy did not change first-token time beyond the run-to-run noise: the ranges overlap. It did keep each prompt family on one pod (1.0 pods per family against 1.33 to 1.67) and cut cold requests from 12-17 to 9. With flow control on, no chat request failed and chat first-token p95 fell from 2.94-3.44 s to 0.33-0.57 s, simulated, while background agents waited 3.2-3.6 s in the router queue. Killing one model server in the middle of a run cut 2 of 334 requests, simulated, and the pod answered again 1.6 s after the fault. I recommend keeping flow control on and not shipping the routing change on this evidence alone; the GPU plan in section 7 would settle it.

## 1. Platform
Deployed from the repository on a clean namespace (`reset.sh`, then `up.sh default`, the client pod, the two traffic classes in `labs/m11/objectives.yaml`, Prometheus and Grafana). The status table (`bash labs/m14/status.sh`) read: gateway programmed, router 1/1 on `/config/default-plugins.yaml`, model servers 3/3, client pod Running, 2 traffic classes, Prometheus and Grafana 1/1. All images are the pinned ones in `labs/opsmate-platform/PINS.md`.

## 2. Baseline
Policy `default`. Workload: the shared-prefix mix of M7, 300 requests per run, seed 7, 3 runs, alternating with the changed case. The model servers ran the simulated KV cache (`labs/m7/sim-own-tokenizer.patch.yaml`) for both cases. Results from `results/baseline-1.json` to `baseline-3.json`: first-token p95 0.19-0.551 s (simulated), cache hit ratio 0.815-0.833, cold requests 12-17, pods per family 1.33-1.67, failed requests 0 in every run. The p95 of 0.551 s comes from the first run only; the other two are 0.19 and 0.209 s.

## 3. Routing change
One change: the router policy `approx-prefix` instead of `default`. Same servers, same mix, 3 runs, order baseline, change, baseline, change, baseline, change. Results from `results/improved-1.json` to `improved-3.json`: first-token p95 0.205-0.235 s (simulated), hit ratio 0.833-0.841, cold requests 9, pods per family 1.0, failed requests 0. The first-token ranges overlap (0.19-0.551 and 0.205-0.235), and the hit-ratio ranges touch at 0.833, so those two differences are not larger than the noise between identical runs. Two differences are larger than the noise: pods per family (1.0 against 1.33-1.67) and cold requests (9 against 12-17). Verdict: the policy behaves as designed, but this simulated workload does not show a first-token gain.

## 4. Traffic classes under a burst
Flow control off (router `default`) against on (router `flow`), 3 alternating runs each, 50 s, 2 chat requests a second plus 24 background agent workers, `results/burst-off-1.jsonl` to `burst-flow-3.jsonl`. Chat first-token p95, simulated: 2.94-3.44 s off, 0.33-0.57 s on; chat p50 1.62-1.77 s off, 0.18-0.23 s on. No chat request failed in any run (74 answered per run). Agents were not refused (0 with status 429); they waited in the router queue, p95 queue time 3.22-3.55 s, and their first-token p95 rose from 3.04-3.12 s to 3.36-3.69 s. Agent answers per second overlap (7.45-7.78 off, 6.98-8.25 on). The dashboard screenshot `results/dashboard.png` (last 30 minutes of the opsmate-sli dashboard) shows the routing runs, the burst runs (the router's first-token p95 over all streams rises to 3-4 s while agents run, which is the agents' queue time, not the chat users'), and the incident run at the end. It does not show chat and agents apart, so the class figures above come from the run files, not from the screenshot.

## 5. Incident
During a steady two-minute run of 334 requests (simulated model times) the process of model server `sim-79786dc7cd-r692b` was killed 46.2 s into the run. 332 requests were answered, 2 streams were cut and 0 returned an error. Both cut requests were already in flight (sent 1.1 s before the kill); none sent after the kill failed. The pod answered requests again 1.6 s after the fault; its container restarted once and the pod was not deleted. Details in `incident-note.md`; files `results/incident-1.jsonl`, `.event`, `.event.log`.

## 6. What the simulation supports
- The router keeps a family of prompts on one pod under the prefix policy (pods per family 1.0, from `improved-1..3.json`). Simulated cache, real router.
- Flow control protects interactive requests under a burst: no chat failure and a lower chat first-token time with it on (`burst-flow-*.jsonl` against `burst-off-*.jsonl`), at the price of queue time for agents.
- A killed model server costs the requests that were in flight on it and recovers in seconds, because the router and the gateway stop sending to a pod that stops answering (`incident-1.jsonl`).

## 7. Production assumptions and the GPU validation plan
Assumptions, none of them tested here: (a) real prefill cost per uncached token is large enough that cache hits move first-token time, which the simulation sets to 3 ms per token; (b) real requests share prefixes the way the M7 mix does; (c) agent traffic arrives in bursts of this size relative to capacity; (d) a real model server restarts in seconds, not minutes (weights take time to load).
Plan, on a GPU cluster with the same manifests: replace the simulated servers with the real model on 4 replicas. Run 3 alternating runs per case, 10 minutes each, at the real request mix. Pass criteria: (1) routing change: first-token p95 range for the change lies entirely below the baseline range, otherwise do not roll it out; (2) flow control: chat p95 stays within 1.5 times its idle value while agents run at 3 times the chat rate, and agents are queued or refused rather than dropped silently; (3) pod failure: kill one pod under load and measure cut requests and the time until the replacement serves its first request including model load; if it exceeds 120 s, add a second replica per pool before launch.

## 8. What was not tested
One model, one request mix, one kill signal on one pod, three replicas, one run of each fault. No real GPU, no real tokenizer service (the sims used their own), no multi-tenant fairness, no router failure, no sustained load beyond two minutes. The numbers say nothing about capacity or cost.
