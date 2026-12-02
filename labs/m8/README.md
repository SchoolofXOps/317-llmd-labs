# labs/m8: prefill/decode disaggregation

| Path | What it is |
|---|---|
| `sim-per-token.patch.yaml` | Step 2: turns the three base sims into four AGGREGATED pods whose time to first token grows with the prompt (the baseline). |
| `pd/prefill.yaml`, `pd/decode.yaml` | Step 3: the two role pools. Decode pods run the routing sidecar (port 8000) in front of the simulator (port 8200). |
| `pd/sidecar-trace.patch.yaml` | Deep Dive: sidecar logging at TRACE level (prints the request bodies it sends). |
| `policies/pd.values.yaml` | Router policy: `disagg-profile-handler`, a `prefill` and a `decode` profile, `prefix-based-pd-decider` (threshold 64 tokens). |
| `policies/pd-always.values.yaml`, `policies/pd-rollout.values.yaml` | Deep Dive: split every request; and the DisaggregatedSet rollout screener. |
| `policy.sh <name>` | Changes only the router policy (a `helm upgrade`). Looks in `policies/` here, then in `labs/m7/policies/` and `labs/opsmate-platform/policies/`. |
| `mix_client.py`, `run.sh <label> <url> [options]`, `report.sh <case> ...` | One seeded mix of short and long prompts, run inside the `loadclient` pod; one table of the runs, with `[lowest-highest]` per case. |
| `trace.sh`, `sweep.sh`, `probe.sh`, `direct.sh`, `counters.sh` | Trace one request across both roles; find the split threshold; count HTTP statuses; use the sidecar by hand; read the per-pod counters. |
| `lib.sh` | Shared helpers. Port-forwards are started by kubectl itself and stopped by the trap (the fix from `labs/m7/lib.sh`). |
| `deep-dive/` | `wire.sh`, `dead-prefiller.sh`, `transfer.sh`, `revisions.sh`, `pairs.sh`, `silent.sh`. |
| `catch-up.sh` | Rebuilds the end state of the lab. |
| `results/` | YOUR run files. Written by you, kept after the Teardown, never published. |
| `checks.json`, `teardown.checks.json`, `deep-dive.checks.json` | Run with `bash labs/verify m8 [teardown\|deep-dive]`. |

Run everything from the repository root. All latency figures are SIMULATED. The only new image is the routing sidecar (see `labs/opsmate-platform/PINS.md`).
