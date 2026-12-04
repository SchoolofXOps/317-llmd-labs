# labs/m11: multi-tenancy, flow control and agent traffic

| Path | What it is |
|---|---|
| `objectives.yaml` | The two traffic classes as `InferenceObjective` objects: `interactive` (priority 100) and `background` (priority -10). |
| `policies/flow.values.yaml` | Router policy `flow`: flow control on, a concurrency-based saturation detector, one queue family per priority, round-robin between tenants, an 8 s queue time-out. |
| `policies/flow-strict.values.yaml` | The same, but one shared first-come-first-served line per priority (no fairness between tenants). |
| `policy.sh <name>` | Switch ONLY the router policy (a `helm upgrade`). `bash labs/m11/policy.sh default` turns flow control off again. |
| `load.py`, `run.sh <label> [seconds] [warmup]` | One seeded run of two kinds of client at once (interactive chat, background agents with retries), from inside the `loadclient` pod. Writes `results/<label>.jsonl` and `.uptime`. |
| `report.sh <label> ...`, `tenants.sh <label> ...` | Per-class and per-tenant tables from run files. |
| `compare.sh classes\|tenants <rounds>` | The A/B: alternate two router policies, round after round. |
| `ask.sh` | One request through the gateway; prints what the client sees (status, router headers, body). |
| `burst.sh` | A one-second burst from two tenants through the gateway (optional gateway section). |
| `tenant-limit.yaml` | A per-tenant ceiling at the gateway (`AgentgatewayPolicy`, conditional local rate limit). |
| `deep-dive/` | Deep Dive values files and helpers. |
| `catch-up.sh` | Rebuilds the end state of the lab on top of the M6 end state. |
| `results/` | YOUR run files. Written by you, kept after the Teardown, never published. |
| `checks.json` | The core path of the lab (Steps 1 to 11). Run with `bash labs/verify m11`. |
| `optional.checks.json` | The optional sections of the lab (API versions, shorter wait, fairness, gateway ceiling, metrics, starvation). Run with `bash labs/verify m11 optional`; a check for a section you skipped fails. |
| `teardown.checks.json`, `deep-dive.checks.json` | Run with `bash labs/verify m11 [teardown\|deep-dive]`. |

Run everything from the repository root. All latency figures are SIMULATED. Pins: see `labs/opsmate-platform/PINS.md`.
