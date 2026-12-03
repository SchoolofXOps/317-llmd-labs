#!/usr/bin/env bash
# Client latency of the answers that finished in a time window of a run, from results/<label>.load.log.
#   bash labs/m9/latency.sh <from-s> <to-s> <label> [<label> ...]      seconds are counted from the start of the load
# Prints one line per run: answers, errors, p50 and p95 in seconds. These are SIMULATED seconds: the sim sleeps for them.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FROM="${1:?usage: bash labs/m9/latency.sh <from-s> <to-s> <label> ...}"; TO="${2:?}"; shift 2
printf '%-10s %-9s %-7s %-8s %-8s\n' run answers errors p50_s p95_s
for L in "$@"; do
  F="${HERE}/results/${L}.load.log"; [ -f "${F}" ] || continue
  T0=$(awk '/^load-start/ {print $2}' "${F}")
  ERR=$(awk -v t0="${T0}" -v a="${FROM}" -v b="${TO}" '!/^load-/ && $1 - t0 >= a && $1 - t0 < b && $2 != 200' "${F}" | wc -l | tr -d ' ')
  awk -v t0="${T0}" -v a="${FROM}" -v b="${TO}" '!/^load-/ && $2 == 200 && $1 - t0 >= a && $1 - t0 < b {print $3}' "${F}" | sort -n \
    | awk -v L="${L}" -v e="${ERR}" '{v[NR] = $1} END {if (NR == 0) {printf "%-10s no answers in the window\n", L; exit}
        printf "%-10s %-9d %-7s %-8.2f %-8.2f\n", L, NR, e, v[int((NR + 1) / 2)], v[int(NR * 0.95 + 0.999)]}'
done
