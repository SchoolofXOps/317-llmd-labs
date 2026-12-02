# labs/m6: load-aware routing

| Path | What it is |
|---|---|
| `mix.sh <label> <url> [options]` | Runs ONE seeded request mix against a target (the `sim` Service or the gateway) with M3's client, plus the queue sampler and TTFT probe. Writes `results/<label>.json`. |
| `probe.py` | Runs in the `loadclient` pod next to the load: samples every pod's queue and sends one streaming request every 0.5 s. |
| `report.sh [prefix ...]` | Prints a table of the runs in `results/` and one summary line per case (mean and lowest-highest). |
| `park.sh <prefix>` | Builds one known pool state (one pod holds a queue of 3) and sends 12 traced requests. `park.py` is its in-cluster part. |
| `explain.sh <request-id>` | Reads the router log for one request: filter, raw score per scorer, weighted total per pod, chosen pod. |
| `decisions.sh [N]` | Counts how many pods were left after the filter in the router's last N decisions. |
| `queue-off.values.yaml` | Step 9: the load-aware policy with the queue-scorer weight at 0. |
| `broken-ref.values.yaml`, `broken-type.values.yaml` | Step 10: two deliberate config mistakes. |
| `deep-dive/` | Deep Dive policies (`queue-only`, `token-prompt`, `token-output`, `token-output-noflag`, `queue-stale`) and helpers (`heavy.sh`, `cycle.sh`). |
| `results/` | YOUR run files. Written by you, kept after the Teardown, never published. |
| `checks.json`, `teardown.checks.json`, `deep-dive.checks.json` | Run with `bash labs/verify m6 [teardown\|deep-dive]`. |

Run everything from the repository root. All latency figures are SIMULATED.
