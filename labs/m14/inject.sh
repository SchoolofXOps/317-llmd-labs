#!/usr/bin/env bash
# Start the incident. For about two minutes a steady client sends requests through the gateway. At a moment you do not know, one model
# server is killed (its process, from the node, the way a real fault would). The pod is not deleted: its container restarts by itself.
# Your job is to find out what happened from the evidence. Nothing here tells you which pod or when.
#   bash labs/m14/inject.sh <label> [seconds]        default 120 seconds; writes labs/m14/results/<label>.* (jsonl, event, event.log, uptime)
# Start it, then watch the platform as you would on call (kubectl get pods -w in another terminal, the dashboard).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; ROOT="$(dirname "${HERE}")"
LABEL="${1:?usage: bash labs/m14/inject.sh <label> [seconds]}"; SECS="${2:-120}"
mkdir -p "${HERE}/results"
. "${ROOT}/m12/lib.sh"
wait_settled || { echo "the gateway is not answering; fix the platform first (bash labs/m14/status.sh)" >&2; exit 1; }
AT=$((25 + $(od -An -N2 -tu2 /dev/urandom | tr -d ' ') % 36))   # between 25 and 60 seconds into the run
echo "incident run '${LABEL}' started: ${SECS} seconds of steady traffic. Something will break in this window."
bash "${ROOT}/m12/event.sh" "m14-${LABEL}" "${SECS}" "${AT}" bash "${ROOT}/m12/fault.sh" crash busiest >/dev/null
for ext in jsonl event event.log uptime; do cp "${ROOT}/m12/results/m14-${LABEL}.${ext}" "${HERE}/results/${LABEL}.${ext}"; done
for _ in $(seq 1 90); do [ "$(ready_sims)" = "3" ] && break; sleep 2; done
echo "run finished: labs/m14/results/${LABEL}.jsonl (every request), .event (the moment of the fault), .event.log (what was hit)."
echo "a copy sits in labs/m12/results/m14-${LABEL}.* so that the M12 report scripts can read it"
