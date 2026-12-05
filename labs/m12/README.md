# labs/m12: reliability and day-two operations

| Path | What it is |
|---|---|
| `probe.py`, `event.sh <label> <seconds> <at> <command>` | The probe: 3 streamed requests a second from inside the `loadclient` pod, one JSON line per request. `event.sh` runs it and fires one command (the event) `<at>` seconds in. Writes `results/<label>.jsonl`, `.event`, `.event.log` and `.uptime`. |
| `report.sh <label> ...`, `victim.sh <label> ...`, `count.sh <prefix>` | Tables from run files: sent, ok, cut, err and the failure window per run; which pod was hit and when it answered again; failed requests summed over runs (used by the checks). |
| `fault.sh` | Break one pod from the kind node: `crash`, `freeze`, `freeze-for`, `thaw`, `crash-gateway`, `crash-leader`, `crash-router`. |
| `router.sh [--atomic] [--timeout T] [values ...]` | `helm upgrade` of the router release. With no values file it puts the router back on the default policy with the `Recreate` strategy (the M6 end state). |
| `validate.sh <values ...>` | Start a throwaway copy of the router with a config and report whether it loads, before the live router is touched. |
| `router-bad.values.yaml`, `router-v3.values.yaml`, `router-rolling.values.yaml` | A config with a mistake, a harmless change (log level), and a rolling strategy with `maxUnavailable: 0`. |
| `compare.sh badconfig\|restart <rounds> [first]` | The A/B: `Recreate` against the rolling strategy, alternating, for a bad config (`--atomic`) or a routine change. |
| `rollout.sh`, `rollout-compare.sh <rounds>`, `sim-hardened.yaml`, `sim-recreate.yaml` | Roll the model servers in three variants (optional section). |
| `sim-pdb.yaml`, `pdb-demo.sh`, `evict.sh` | What a PodDisruptionBudget refuses (optional section). |
| `blue-green/` | The green pool, its router values, the route split, the spread count and the canary (optional section). |
| `router-ha-leader.values.yaml`, `router-ha-active.values.yaml` | Two router replicas, leader-elected (optional section) and all-active (Deep Dive). |
| `backup.sh`, `incident-note.template.md` | Save the platform's state; the incident note template (optional sections). |
| `retry-policy.yaml`, `sim-flaky.yaml`, `sim-recreate.yaml`, `deep-dive/` | Deep Dive files and helpers. |
| `catch-up.sh` | Rebuilds what the Deep Dive needs on top of the M6 end state (platform on the default policy, client pod). |
| `results/` | YOUR run files. Written by you, kept after the Teardown, never published. |
| `checks.json` | The core path of the lab (Steps 1 to 9). Run with `bash labs/verify m12`. |
| `optional.checks.json` | The optional sections of the lab (gateway delete, routine change, model-server rollout, traffic split, two router replicas, backup, incident note). Run with `bash labs/verify m12 optional`; a check for a section you skipped fails. |
| `teardown.checks.json`, `deep-dive.checks.json` | Run with `bash labs/verify m12 [teardown\|deep-dive]`. |

Run everything from the repository root. All latency figures are SIMULATED. Pins: see `labs/opsmate-platform/PINS.md`.
