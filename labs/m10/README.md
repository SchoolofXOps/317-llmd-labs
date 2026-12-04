# labs/m10: observability and benchmarking

| Path | What it is |
|---|---|
| `grafana/grafana.yaml`, `grafana/install.sh [remove]` | Grafana (one Deployment, no volume) with the Prometheus data source and the dashboard folder provisioned from ConfigMaps. |
| `grafana/dashboards/opsmate-sli.json` | The OpsMate dashboard (our own, dashboards as code): what the user feels, then what the model servers report. |
| `grafana/fetch-upstream.sh` | Downloads the five upstream llm-d dashboards at tag v1.0.0 into `grafana/upstream/` and checks each sha256. |
| `prometheus-rules.values.yaml` | Recording rules and alert rules for the OpsMate SLO. Applied with `PROM_EXTRA_VALUES=labs/m10/prometheus-rules.values.yaml bash labs/opsmate-platform/monitoring/install.sh`. |
| `load.py`, `run.sh <label> open\|closed <rate\|workers> <seconds> [warmup]` | One seeded run of streaming requests, from inside the `loadclient` pod. Open loop (arrivals on a schedule) or closed loop (workers). Writes `results/<label>.jsonl` and `results/<label>.uptime`. |
| `report.sh <label> ...` | Summary table (the same row `run.sh` prints, under a header): first-token time, inter-token time, total time, and the delay a stalled client hides. |
| `views.sh <label>` | One run's first-token time as the client, the router and the model servers saw it. |
| `compare.sh <rounds> [rate] [seconds]` | Lab Step 10, the A/B: 3 replicas against 4, alternating, round after round. |
| `panels.sh <dashboard>` | Reads a dashboard through Grafana's API and says which panels have data. |
| `q.sh '<promql>'` | One PromQL question, asked inside the Prometheus pod. |
| `perfclient.yaml`, `inference-perf.yaml`, `perf-run.sh` | Optional lab section: the upstream inference-perf tool (v0.7.1), installed with pip in its own pod, and its run against the gateway. |
| `policies/tracing.values.yaml`, `tracing.sh on\|off` | Deep Dive: the router's own tracing, spans printed to its log. |
| `deep-dive/` | Deep Dive helpers. |
| `catch-up.sh` | Rebuilds the end state of the lab (Prometheus with rules, Grafana, load client). |
| `results/` | YOUR run files. Written by you, kept after the Teardown, never published. |
| `checks.json`, `optional.checks.json`, `teardown.checks.json`, `deep-dive.checks.json` | Run with `bash labs/verify m10 [optional\|teardown\|deep-dive]`. `checks.json` covers the core path of the lab, `optional.checks.json` its optional sections. |

Run everything from the repository root. All latency figures are SIMULATED. Pins: see `labs/opsmate-platform/PINS.md`.
