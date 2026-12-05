# labs/m14: capstone, operate the OpsMate platform alone

The lab is a brief with five tasks and acceptance checks. You use the scripts of the earlier labs; this folder holds only what a capstone adds.

| Path | What it is |
|---|---|
| `status.sh` | One table of what is deployed: gateway, router and policy, flow control, model servers, client pod, traffic classes, Prometheus, Grafana. Reads only. |
| `inject.sh <label> [seconds]` | The incident. Two minutes of steady traffic; at a moment you do not choose, one model-server process is killed from the node. Writes `results/<label>.jsonl`, `.event`, `.event.log`, `.uptime` and prints nothing about which pod or when. |
| `report.template.md`, `incident-note.template.md` | Copy to `report.md` and `incident-note.md` in this folder and fill in. Replace every `<<...>>`. |
| `accept.sh` | The helpers behind `checks.json`. Each subcommand prints one line about your files or the cluster. Run one by hand to see what a check saw: `bash labs/m14/accept.sh runs-routing`. |
| `catch-up.sh` | The Teardown: back to the M6 end state (default policy, three plain model servers, no client pod, no monitoring). Safe to repeat. |
| `results/` | YOUR run files, screenshot and any other evidence. Kept after the Teardown, never published. |
| `sample/` | The reference run of the course author: the run files, the filled report and incident note that the Deep Dive walks through. Read it after you hand in your own. |
| `checks.json`, `teardown.checks.json`, `deep-dive.checks.json` | Run with `bash labs/verify m14 [teardown\|deep-dive]`. |

Run everything from the repository root. All latency figures are SIMULATED. Pins: see `labs/opsmate-platform/PINS.md`.
