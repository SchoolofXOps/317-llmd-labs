# labs/m9: autoscaling and workload placement

| Path | What it is |
|---|---|
| `policies/autoscale.values.yaml` | Router policy: the chart's default scoring plus `inflight-load-producer`, so `llm_d_epp_inflight_requests` is published. |
| `policies/autoscale-noprefix.values.yaml` | Deep Dive: the same without `prefix-cache-scorer`. |
| `policy.sh <name>` | Changes only the router policy (a `helm upgrade`). Looks in `policies/` here, then in `labs/m8/policies/`, `labs/m7/policies/` and `labs/opsmate-platform/policies/`. |
| `sim-coldstart.patch.yaml` | Lab Step 3: the sims need 30 s before `/health/ready` passes (stand-in for loading a model). |
| `scaledobject.yaml`, `scaledobject-guarded.yaml`, `scaledobject-waiting.yaml` | KEDA ScaledObjects: in-flight (lab Step 6); in-flight with `clamp_min` (optional scale-down section); the pods' own waiting count (Deep Dive). |
| `load.py`, `burst.sh <label> <workers> <load-s> <settle-s>` | One seeded closed-loop load, run inside the `loadclient` pod, watched every 5 s. Writes `results/<label>.load.log`, `.timeline.tsv` and `.picks.jsonl`. |
| `latency.sh`, `lag.sh`, `share.sh`, `newpod.sh` | Read the result files: latency in a time window; where the scale-up time went; the share the new pods took; what the router scored for them. |
| `cpu.sh`, `drain.sh`, `q.sh`, `mem.sh` | CPU against load; delete a pod with requests in flight; one PromQL question; memory of the node. |
| `placement/` | Optional placement section and Deep Dive Part 5: `demo.yaml` (stand-in Deployment), patches for selector, GPU counter, spread and anti-affinity, `show.sh`. |
| `deep-dive/hpa-math.sh` | Deep Dive Part 1. |
| `catch-up.sh` | Rebuilds the end state of the lab. |
| `results/` | YOUR run files. Written by you, kept after the Teardown, never published. |
| `checks.json`, `optional.checks.json`, `teardown.checks.json`, `deep-dive.checks.json` | Run with `bash labs/verify m9 [optional\|teardown\|deep-dive]`. `checks.json` covers the core path; `optional.checks.json` covers the optional scale-down and placement sections. |

Prometheus and KEDA are installed by `labs/opsmate-platform/monitoring/install.sh` and `labs/opsmate-platform/autoscaling/install.sh` (each takes `remove`). Run everything from the repository root. All latency figures are SIMULATED. Pins: see `labs/opsmate-platform/PINS.md`.
