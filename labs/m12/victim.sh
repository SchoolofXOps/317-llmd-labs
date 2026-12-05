#!/usr/bin/env bash
# After a crash or freeze run: which pod was hit, how many requests sent AFTER the fault still failed, and how long until that pod
# answered a request again.   bash labs/m12/victim.sh <label> [<label> ...]
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
printf '%-10s %-24s %12s %14s\n' run victim failed_after back_after_s
for L in "$@"; do
  V="$(sed -n 's/^pod //p' "${HERE}/results/${L}.event.log" | head -n 1)"; E="$(cat "${HERE}/results/${L}.event")"
  jq -rs --arg L "${L}" --arg v "${V}" --argjson e "${E}" '
    [.[] | select(.t != null)] as $r
    | ([$r[] | select(.t > $e and (.status != 200 or (.done | not)))] | length) as $failed
    | ([$r[] | select(.pod == $v and .t > $e and .done) | .t - $e] | min) as $back
    | "\($L)\t\($v)\t\($failed)\t\(if $back == null then "-" else ($back * 10 | round / 10 | tostring) end)"' "${HERE}/results/${L}.jsonl" \
  | awk -F'\t' '{printf "%-10s %-24s %12s %14s\n", $1,$2,$3,$4}'
done
