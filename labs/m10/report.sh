#!/usr/bin/env bash
# Summarise benchmark runs from labs/m10/results/<label>.jsonl. Warm-up requests are left out. All times are SIMULATED seconds.
#   bash labs/m10/report.sh <label> [<label> ...]
# Columns: n answers, err errors, ttft p50 and p95 (first token), itl mean in ms, total p50 and p95 (counted from the real send),
# vm_load = the larger of the two Docker-VM 1-minute load averages taken at the start and the end of the run (6 CPUs: above about 6 is busy).
# sched95 = total p95 counted from the moment the request was MEANT to start (open loop only), late = requests sent over 0.5 s late.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
printf '%-12s %5s %4s %8s %8s %8s %8s %8s %8s %5s %7s\n' run n err ttft50 ttft95 itl_ms tot50 tot95 sched95 late vm_load
for L in "$@"; do
  F="${HERE}/results/${L}.jsonl"; [ -f "${F}" ] || { echo "no results for ${L}" >&2; continue; }
  jq -rs --arg L "${L}" '
    def pct($p): if length == 0 then null else sort | .[((length * $p) | ceil) - 1 | if . < 0 then 0 else . end] end;
    def f($x): if $x == null then "-" else ($x * 100 | round / 100 | tostring) end;
    [.[] | select(.header != true and .summary != true and .warm == false)] as $r
    | [$r[] | select(.status == 200)] as $ok
    | "\($L)\t\($ok | length)\t\($r | length - ($ok | length))\t\(f([$ok[].ttft] | pct(0.5)))\t\(f([$ok[].ttft] | pct(0.95)))\t\(if ($ok | length) == 0 then "-" else ([$ok[].itl | select(. != null)] | (add / length * 1000 | round)) end)\t\(f([$ok[].total] | pct(0.5)))\t\(f([$ok[].total] | pct(0.95)))\t\(f([$ok[].total_sched] | pct(0.95)))\t\([$r[] | select(.wait > 0.5)] | length)"' "${F}" \
  | awk -F'\t' -v vm="$(awk '/^(start|end)/ {for (i = 1; i <= NF; i++) if ($i == "vm") v = (v == "" || $(i+1) + 0 > v) ? $(i+1) + 0 : v} END {print v}' "${HERE}/results/${L}.uptime" 2>/dev/null)" '{printf "%-12s %5s %4s %8s %8s %8s %8s %8s %8s %5s %7s\n", $1,$2,$3,$4,$5,$6,$7,$8,$9,$10,vm}'
done
