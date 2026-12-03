#!/usr/bin/env bash
# Summarise runs from labs/m11/results/<label>.jsonl, one row per class. Warm-up requests are left out. All times are SIMULATED seconds.
#   bash labs/m11/report.sh <label> [<label> ...]
# class   chat = interactive users, agent = background code-review agents
# ok      answers (HTTP 200)      shed  refused with 429      other  anything else (503, 500, client errors)
# ttft    seconds to the first token, p50 and p95, over the answers
# qwait   seconds the router held the request in its queue (header x-llm-d-flow-queue-duration-ms), p95; "-" with flow control off
# per_s   answers per second over the measured part of the run
# vm_load the larger of the two Docker-VM 1-minute load averages taken at the start and the end of the run (6 CPUs: above about 6 is busy)
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
printf '%-12s %-6s %5s %5s %5s %8s %8s %8s %7s %7s\n' run class ok shed other ttft50 ttft95 qwait95 per_s vm_load
for L in "$@"; do
  F="${HERE}/results/${L}.jsonl"; [ -f "${F}" ] || { echo "no results for ${L}" >&2; continue; }
  VM="$(awk '/^(start|end)/ {for (i = 1; i <= NF; i++) if ($i == "vm") v = (v == "" || $(i+1) + 0 > v) ? $(i+1) + 0 : v} END {print v}' "${HERE}/results/${L}.uptime" 2>/dev/null)"
  jq -rs --arg L "${L}" --arg vm "${VM:--}" '
    def pct($p): if length == 0 then null else sort | .[((length * $p) | ceil) - 1 | if . < 0 then 0 else . end] end;
    def f($x): if $x == null then "-" else ($x * 100 | round / 100 | tostring) end;
    (.[0].seconds - .[0].warmup) as $span
    | [.[] | select(.cls != null and .warm == false)] as $r
    | ("chat", "agent") as $c
    | [$r[] | select(.cls == $c)] as $x
    | [$x[] | select(.status == 200)] as $ok
    | "\($L)\t\($c)\t\($ok | length)\t\([$x[] | select(.status == 429)] | length)\t\([$x[] | select(.status != 200 and .status != 429)] | length)\t\(f([$ok[].ttft] | pct(0.5)))\t\(f([$ok[].ttft] | pct(0.95)))\t\(f(([$ok[].queue_ms | select(. != null)] | pct(0.95)) as $q | if $q == null then null else $q / 1000 end))\t\($ok | length / $span * 100 | round / 100)\t\($vm)"' "${F}" \
  | awk -F'\t' '{printf "%-12s %-6s %5s %5s %5s %8s %8s %8s %7s %7s\n", $1,$2,$3,$4,$5,$6,$7,$8,$9,$10}'
done
