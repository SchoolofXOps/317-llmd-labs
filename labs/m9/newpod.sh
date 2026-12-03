#!/usr/bin/env bash
# What did the router think of the pods that joined during a burst? burst.sh keeps the router's candidate scores for every
# request in results/<label>.picks.jsonl. For each pod that first appears at least 20 seconds after the first request, this
# prints, per 10-second step from its first appearance: how many requests it was a candidate for, how many it won, its average
# score, the best score of any other candidate, and the running requests the router saw on it and on the others.
#   bash labs/m9/newpod.sh <label>      e.g.  bash labs/m9/newpod.sh scale-1
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
F="${HERE}/results/${1:?usage: bash labs/m9/newpod.sh <label>}.picks.jsonl"
[ -s "${F}" ] || { echo "no ${F}: run burst.sh with that label first" >&2; exit 2; }
jq -s -r '
  (map(select(.cands)) ) as $C
  | (map(select(.win) | {key: .id, value: .win}) | from_entries) as $W
  | (map(select(.plug))) as $P
  | ($C | map(.t) | min) as $t0
  | ($C | map(. as $r | .cands[] | {n, t: $r.t}) | group_by(.n) | map({n: .[0].n, first: (map(.t) | min)})) as $first
  | ($first | map(select(.first > $t0 + 20))) as $late
  | $late[] as $p
  | "pod ..\($p.n | .[-5:]) first seen +\($p.first - $t0)s after the first request",
    ( [$C[] | select(.t >= $p.first) | . as $r
        | {step: ((($r.t - $p.first) / 10 | floor) * 10), won: ($W[$r.id] == $p.n),
           mine: ($r.cands[] | select(.n == $p.n)),
           others: ([$r.cands[] | select(.n != $p.n) | .s] | max // 0),
           orun: (([$r.cands[] | select(.n != $p.n) | (.run // 0)] | add // 0) / (([$r.cands[] | select(.n != $p.n)] | length) | if . == 0 then 1 else . end))}]
      | group_by(.step) | .[]
      | "  +\(.[0].step)s  candidate_for=\(length)  won=\([.[] | select(.won)] | length)  its_score=\((map(.mine.s) | add / length * 100 | round) / 100)  best_other_score=\((map(.others) | add / length * 100 | round) / 100)  its_running=\((map(.mine.run) | add / length * 10 | round) / 10)  others_running=\((map(.orun) | add / length * 10 | round) / 10)" ),
    ( [$P[] | select(.t >= $p.first and .t < $p.first + 30)] | group_by(.plug) | .[]
      | "  first 30 s, \(.[0].plug): its mean score \(([.[] | select(.n == $p.n) | .s] | add / length * 100 | round) / 100), the other pods mean \(([.[] | select(.n != $p.n) | .s] | add / length * 100 | round) / 100)" )
' "${F}"
