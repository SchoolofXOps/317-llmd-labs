#!/usr/bin/env bash
# What the client saw around the event, from labs/m12/results/<label>.jsonl and <label>.event. All times in seconds; model times are SIMULATED.
#   bash labs/m12/report.sh <label> [<label> ...]
# sent    requests sent        ok   HTTP 200 and the stream ended with [DONE]
# cut     HTTP 200 but the stream stopped early     err  any other outcome (500, 503, 404, connection errors, time-outs)
# first   seconds from the event to the first request that failed (a request counts when it was SENT)    last   the same for the last failed request
# slow    requests that took longer than 5 s from send to the last byte (a healthy request takes about 1 s)      vm_load  larger VM 1-minute load, start or end
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
printf '%-18s %5s %5s %4s %4s %7s %7s %5s %7s\n' run sent ok cut err first last slow vm_load
for L in "$@"; do
  F="${HERE}/results/${L}.jsonl"; [ -f "${F}" ] || { echo "no results for ${L}" >&2; continue; }
  EV="$(cat "${HERE}/results/${L}.event" 2>/dev/null || echo 0)"
  VM="$(awk '/^(start|end)/ {for (i = 1; i <= NF; i++) if ($i == "vm") v = (v == "" || $(i+1) + 0 > v) ? $(i+1) + 0 : v} END {print v}' "${HERE}/results/${L}.uptime" 2>/dev/null)"
  jq -rs --arg L "${L}" --arg vm "${VM:--}" --argjson ev "${EV}" '
    [.[] | select(.t != null)] as $r
    | [$r[] | select(.status == 200 and .done)] as $ok
    | [$r[] | select(.status == 200 and (.done | not))] as $cut
    | [$r[] | select(.status != 200)] as $err
    | [($cut + $err)[] | .t - $ev] as $bad
    | def f($x): if $x == null then "-" else ($x * 10 | round / 10 | tostring) end;
    "\($L)\t\($r | length)\t\($ok | length)\t\($cut | length)\t\($err | length)\t\(f($bad | min))\t\(f($bad | max))\t\([$r[] | select(.total > 5)] | length)\t\($vm)"' "${F}" \
  | awk -F'\t' '{printf "%-18s %5s %5s %4s %4s %7s %7s %5s %7s\n", $1,$2,$3,$4,$5,$6,$7,$8,$9}'
done
