#!/usr/bin/env bash
# Per-tenant view of the agent traffic in runs from labs/m11/results/<label>.jsonl. Warm-up requests are left out. Times are SIMULATED seconds.
#   bash labs/m11/tenants.sh <label> [<label> ...]
# tenant  the fairness ID the agent sent     ok  answers     qwait  seconds in the router queue, p50 and p95 (header x-llm-d-flow-queue-duration-ms)
# per_s   answers per second over the measured part of the run
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
printf '%-16s %-8s %5s %5s %8s %8s %7s\n' run tenant ok shed qwait50 qwait95 per_s
for L in "$@"; do
  F="${HERE}/results/${L}.jsonl"; [ -f "${F}" ] || { echo "no results for ${L}" >&2; continue; }
  jq -rs --arg L "${L}" '
    def pct($p): if length == 0 then null else sort | .[((length * $p) | ceil) - 1 | if . < 0 then 0 else . end] end;
    def f($x): if $x == null then "-" else ($x / 1000 * 100 | round / 100 | tostring) end;
    (.[0].seconds - .[0].warmup) as $span
    | [.[] | select(.cls == "agent" and .warm == false)] | group_by(.tenant)[]
    | . as $x | [$x[] | select(.status == 200)] as $ok
    | "\($L)\t\($x[0].tenant)\t\($ok | length)\t\([$x[] | select(.status == 429)] | length)\t\(f([$ok[].queue_ms | select(. != null)] | pct(0.5)))\t\(f([$ok[].queue_ms | select(. != null)] | pct(0.95)))\t\($ok | length / $span * 100 | round / 100)"' "${F}" \
  | awk -F'\t' '{printf "%-16s %-8s %5s %5s %8s %8s %7s\n", $1,$2,$3,$4,$5,$6,$7}'
done
