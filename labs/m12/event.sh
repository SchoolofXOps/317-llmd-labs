#!/usr/bin/env bash
# Run the steady probe, and at a chosen second run ONE command (the "event": kill a pod, restart the router, ...). Everything the client saw is
# written to labs/m12/results/<label>.jsonl, the moment of the event to <label>.event, the host and VM load to <label>.uptime.
#   bash labs/m12/event.sh <label> <seconds> <event-at-second> <command> [args...]
# Settings in front as variables: RATE=3 TOKENS=150 CLIENT_TIMEOUT=20 SEED=42 PROMPT_SEED=<SEED>
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
LABEL="${1:?usage: bash labs/m12/event.sh <label> <seconds> <event-at-second> <command> [args...]}"; SECS="${2:?}"; AT="${3:?}"; shift 3
OUT="${HERE}/results/${LABEL}"; mkdir -p "${HERE}/results"
loadline start > "${OUT}.uptime"
k exec -i loadclient -- env SECONDS_TOTAL="${SECS}" RATE="${RATE:-3}" TOKENS="${TOKENS:-150}" CLIENT_TIMEOUT="${CLIENT_TIMEOUT:-20}" SEED="${SEED:-42}" \
  PROMPT_SEED="${PROMPT_SEED:-${SEED:-42}}" python -u - < "${HERE}/probe.py" > "${OUT}.jsonl" &
echo $! >> "${PIDFILE}"; PROBE=$!
for _ in $(seq 1 150); do grep -q '"header"' "${OUT}.jsonl" 2>/dev/null && break; sleep 1; done   # the probe has settled and started
sleep "${AT}"
EV="$(now)"
"$@" > "${OUT}.event.log" 2>&1 || echo "event command exited non-zero" >> "${OUT}.event.log"
T0="$(sed -n 's/^T0 //p' "${OUT}.event.log" | head -n 1)"   # a command that knows the exact moment prints it
echo "${T0:-${EV}}" > "${OUT}.event"
wait "${PROBE}" || true
loadline end >> "${OUT}.uptime"
bash "${HERE}/report.sh" "${LABEL}"
