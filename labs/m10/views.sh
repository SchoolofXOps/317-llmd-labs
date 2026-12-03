#!/usr/bin/env bash
# Three views of the same run's first-token time: what the client measured, what the router recorded, and what the model servers recorded.
#   bash labs/m10/views.sh <label>
# Waits 15 s so Prometheus has scraped the end of the run. The client number leaves out the warm-up; the two Prometheus numbers
# cannot (a histogram has no per-request timestamps), so they include it. Times are SIMULATED seconds.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
LABEL="${1:?usage: bash labs/m10/views.sh <label>}"; F="${HERE}/results/${LABEL}.jsonl"
SECS="$(jq -r 'select(.header == true) | .seconds' "${F}")"; WIN=$((SECS + 25))
sleep 15
printf '%-52s %8s %8s\n' "first-token time, run ${LABEL}" p50 p95
jq -rs 'def pct($p): sort | .[((length * $p) | ceil) - 1]; [.[] | select(.status? == 200 and .warm == false) | .ttft] | "\(pct(0.5)) \(pct(0.95))"' "${F}" \
  | awk '{printf "%-52s %8.2f %8.2f\n", "client (load.py, measured by the sender)", $1, $2}'
for spec in 'router (llm_d_epp_request_ttft_seconds)|sum by (le) (increase(llm_d_epp_request_ttft_seconds_bucket{streaming="true"}[WIN]))' \
            'model servers (vllm:time_to_first_token_seconds)|sum by (le) (increase(vllm:time_to_first_token_seconds_bucket{job="sim"}[WIN]))'; do
  name="${spec%%|*}"; sel="${spec#*|}"; sel="${sel//WIN/${WIN}s}"
  p50="$(prom "histogram_quantile(0.5, ${sel})")"; p95="$(prom "histogram_quantile(0.95, ${sel})")"
  printf '%-52s %8.2f %8.2f\n' "${name}" "${p50}" "${p95}"
done
