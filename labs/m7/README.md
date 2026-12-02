# labs/m7: prefix cache and cache-aware routing

| Path | What it is |
|---|---|
| `sim-m7.patch.yaml` | Turns on the simulated KV cache, the event stream and a prefill time per uncached token on the sims (Step 3). |
| `sim-own-tokenizer.patch.yaml` | The same patch without `--render-url`: the tokenizer-mismatch break (Step 12). |
| `policy.sh <name>` | Changes only the router policy (a `helm upgrade`). Reads `policies/` here and in `labs/opsmate-platform/policies/`. |
| `policies/` | M7 policies: `precise-balanced` (cache 2, queue 3), `precise-even` (3 and 2), `precise-bad-port` (break), `precise-bad-render` (break), `precise-block32` (experiment), `precise-estimate` (refused at start-up). |
| `prefix_client.py`, `run.sh <label> <url> [options]` | One seeded shared-prefix request mix, run inside the `loadclient` pod. Writes `results/<label>.json`. |
| `report.sh <case> ...` | A table of the runs in `results/` and a summary per case: mean and [lowest-highest]. |
| `tradeoff.py`, `tradeoff.sh <label>` | The staged state of Step 10: one busy pod that holds the prompt, twelve traced requests. |
| `diagnose.sh <label>` | Step 11 and 12 reading of the precise path: scores, events ingested, blocks matched. |
| `render.sh`, `direct.sh`, `counters.sh` | Ask the tokenizer service; send one prompt twice to one pod; read the router's index counters. |
| `asymmetry.sh`, `approx-blind.sh`, `lib.sh` | Copies of the spike's scripts that use this folder's `lib.sh` (port-forwards that stop, ports that never collide). |
| `catch-up.sh` | Rebuilds the end state of the lab. |
| `deep-dive/` | Deep Dive helpers: `depth.sh`, `replace.sh`. |
| `results/` | YOUR run files. Written by you, kept after the Teardown, never published. |
| `checks.json`, `teardown.checks.json`, `deep-dive.checks.json` | Run with `bash labs/verify m7 [teardown\|deep-dive]`. |

Run everything from the repository root. All latency figures are SIMULATED.
