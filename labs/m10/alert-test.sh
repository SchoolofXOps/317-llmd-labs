#!/usr/bin/env bash
# Overload the platform for a while and watch the first-token SLO alert go from inactive to pending to firing, and back.
#   bash labs/m10/alert-test.sh [rate] [load-seconds] [watch-seconds]        default: 14 req/s, 100 s of load, 260 s of watching
# First it waits (up to 6 minutes) for the 5-minute SLI to be clean. Then one line every 10 s: seconds since the start, the 1 m and 5 m first-token SLI (share of streams under 1 s), the state of each alert.
# The load is the open loop of run.sh (label alert-test). Alertmanager is not installed: the alert is visible only in Prometheus.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
RATE="${1:-14}"; LOAD="${2:-100}"; WATCH="${3:-260}"
rule_state() { # rule_state <alertname>: inactive, pending or firing
  papi rules \
    | jq -r --arg n "$1" '[.data.groups[].rules[] | select(.name == $n) | .state] | first // "unknown"'
}
# Start from a quiet window: the 5-minute SLI still remembers any earlier overload, which would make the alert fire too early.
# Wait (up to 6 minutes) until it is at least 0.95 or has no data.
echo "waiting for the 5-minute window to clear..."
for _ in $(seq 1 36); do
  S5="$(prom 'opsmate:ttft_good:ratio_rate5m')"
  case "${S5}" in -|NaN) break;; *) awk -v v="${S5}" 'BEGIN {exit !(v >= 0.95)}' && break;; esac
  sleep 10
done
( MAX_TOKENS=100 bash "${HERE}/run.sh" alert-test open "${RATE}" "${LOAD}" 5 >/dev/null 2>&1 ) &
echo $! >> "${PIDFILE}"
printf '%5s  %-8s %-8s  %-10s %-10s %-10s\n' "t(s)" "sli_1m" "sli_5m" "ttft-burn" "error-rate" "kv-cache"
T0=$(date +%s)
while [ $(( $(date +%s) - T0 )) -lt "${WATCH}" ]; do
  S1="$(prom 'opsmate:ttft_good:ratio_rate1m')"; S5="$(prom 'opsmate:ttft_good:ratio_rate5m')"
  fmt() { case "$1" in -|NaN) echo "-";; *) printf '%.2f' "$1";; esac; }
  printf '%5s  %-8s %-8s  %-10s %-10s %-10s\n' "$(( $(date +%s) - T0 ))" "$(fmt "${S1}")" "$(fmt "${S5}")" \
    "$(rule_state OpsMateTTFTBudgetBurn)" "$(rule_state OpsMateErrorRatioHigh)" "$(rule_state OpsMatePoolKVCacheHigh)"
  sleep 10
done
wait 2>/dev/null || true
