#!/usr/bin/env bash
# One short burst, watched two ways: a poller that reads every model server's /metrics once per second (the truth), and what Prometheus
# stored from its own 10 s scrapes. Also counts the answers two ways (client file, Prometheus counter increase).
#   bash labs/m10/deep-dive/burst-peak.sh <label> <burst-seconds> [workers]        (closed loop, 30 workers by default)
# The poller (poll.py) runs inside the loadclient pod and stops by its own time limit. Output: results/<label>.poll (epoch, sum of waiting).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; M10="$(dirname "${HERE}")"; . "${M10}/lib.sh"
LABEL="${1:?usage: bash labs/m10/deep-dive/burst-peak.sh <label> <burst-seconds> [workers]}"; BURST="${2:?}"; WORKERS="${3:-30}"
IPS="$(k get pods -l app=sim -o json | jq -r '[.items[] | select(.metadata.deletionTimestamp == null) | .status.podIP] | join(" ")')"
LIMIT=$((BURST + 30))
mkdir -p "${M10}/results"
k exec -i loadclient -- env IPS="${IPS}" LIMIT="${LIMIT}" python -u - < "${HERE}/poll.py" > "${M10}/results/${LABEL}.poll" 2>/dev/null &
echo $! >> "${PIDFILE}"
sleep 3
T1="$(date +%s)"
MAX_TOKENS=100 bash "${M10}/run.sh" "${LABEL}" closed "${WORKERS}" "${BURST}" 0 >/dev/null
wait $! 2>/dev/null || true
sleep 15   # let Prometheus scrape the end of the burst
T2="$(date +%s)"
TRUE_PEAK="$(awk '{if ($2 > m) m = $2} END {print m + 0}' "${M10}/results/${LABEL}.poll")"
SEEN="$(papi "query_range?query=$(printf %s 'sum(vllm:num_requests_waiting{job="sim"})' | jq -sRr @uri)&start=$((T1 - 5))&end=${T2}&step=1" \
  | jq '[.data.result[0].values[]?[1] | tonumber] | max // 0')"
ANSWERS="$(jq -s '[.[] | select(.status? == 200)] | length' "${M10}/results/${LABEL}.jsonl")"
# Exact count: the counter after the burst minus the counter before it (the @ modifier asks for the value at a given time).
# Not increase(): over a window barely longer than the burst it extrapolates to the edges of the window and overshoots.
COUNTED="$(prom "sum(vllm:request_success_total{job=\"sim\"} @ ${T2}) - sum(vllm:request_success_total{job=\"sim\"} @ ${T1})")"
printf '%-12s burst %3ss  peak waiting: poller (1 s) %3s   Prometheus (10 s scrape) %3s   |  answers: client %s, Prometheus counters %.0f\n' "${LABEL}" "${BURST}" "${TRUE_PEAK}" "${SEEN}" "${ANSWERS}" "${COUNTED}"
