#!/usr/bin/env bash
# Where did the first-token times of one run fall in a histogram's buckets, and what does histogram_quantile say about them?
#   bash labs/m10/deep-dive/bucket-fill.sh <label> router|pod
# "client" columns come from results/<label>.jsonl (exact). "estimate" columns come from Prometheus (interpolated inside a bucket).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; M10="$(dirname "${HERE}")"; . "${M10}/lib.sh"
LABEL="${1:?usage: bash labs/m10/deep-dive/bucket-fill.sh <label> router|pod}"; WHICH="${2:?router or pod}"
case "${WHICH}" in
  router) M='llm_d_epp_request_ttft_seconds_bucket{streaming="true"}';;
  pod)    M='vllm:time_to_first_token_seconds_bucket{job="sim"}';;
  *) echo "router or pod" >&2; exit 2;;
esac
F="${M10}/results/${LABEL}.jsonl"
SECS="$(jq -r 'select(.header == true) | .seconds' "${F}")"; WIN=$((SECS + 25))
EDGES="$(bash "${M10}/q.sh" "count by (le) (${M})" | awk '{print $2}' | sed 's/le=//' | grep -v Inf | sort -g | tr '\n' ' ')"
echo "bucket edges (s): ${EDGES}"
echo "exact client TTFT values, counted per bucket (requests after the warm-up):"
jq -rs --arg edges "${EDGES}" '[.[] | select(.status? == 200 and .warm == false) | .ttft] as $v
  | ($edges | split(" ") | map(select(length > 0) | tonumber)) as $e
  | [range(0; ($e | length) + 1) as $i | {lo: (if $i == 0 then 0 else $e[$i - 1] end), hi: ($e[$i] // 1e9)}]
  | map(. as $b | {lo: $b.lo, hi: $b.hi, n: ([$v[] | select(. > $b.lo and . <= $b.hi)] | length)}) | map(select(.n > 0))[]
  | "  (\(.lo), \(.hi | if . > 1e8 then "+Inf" else . end)]  \(.n)"' "${F}"
for q in 0.5 0.95; do
  est="$(prom "histogram_quantile(${q}, sum by (le) (increase(${M}[${WIN}s])))")"
  exact="$(jq -rs --argjson q "${q}" '[.[] | select(.status? == 200 and .warm == false) | .ttft] | sort | .[((length * $q) | ceil) - 1]' "${F}")"
  printf 'p%-4s exact (client) %6.3f s   estimate (Prometheus, %s) %6.3f s\n' "$(awk -v q="${q}" 'BEGIN{printf "%d", q*100}')" "${exact}" "${WHICH}" "${est}"
done
echo "mean from _sum / _count (exact, Prometheus): $(prom "sum(increase(${M%_bucket*}_sum${M#*_bucket}[${WIN}s])) / sum(increase(${M%_bucket*}_count${M#*_bucket}[${WIN}s]))" | awk '{printf "%.3f", $1}') s"
