#!/usr/bin/env bash
# Where did the time go between the burst and the new capacity? Read from results/<label>.timeline.tsv (burst.sh).
#   bash labs/m9/lag.sh scale-1 scale-2 scale-3
# t is seconds since the burst script started; samples are 5 s apart, so every figure is good to about 5 s.
#   load_seen     first sample with requests in flight at the router
#   decision      first sample where the HPA's desired count is above the minimum ("none" if it never was)
#   capacity      first sample where all the wanted pods are Ready
#   cold_start_s  capacity minus decision
#   decision_lag  decision minus load_seen
#   pulled_back   first sample after capacity arrived where the HPA wants fewer pods than its peak while 6 or more requests are still in
#                 flight (a signal that falls once capacity arrives does this); "no" if it never did
#   back_to_min   first sample after the load where the Ready count is back to the minimum
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
printf '%-17s %-10s %-10s %-10s %-9s %-13s %-13s %-12s %s\n' run load_seen decision capacity peak_pods cold_start_s decision_lag pulled_back back_to_min
for L in "$@"; do
  F="${HERE}/results/${L}.timeline.tsv"; [ -f "${F}" ] || continue
  awk -F'\t' -v L="${L}" 'function p(x) {return (x == "" ? "none" : "+" x)}
    NR == 1 {next}
    NR == 2 {min = $4}
    $2 != "-" && $2 + 0 > 0 && seen == "" {seen = $1}
    $6 != "-" && $6 + 0 > min && dec == "" {dec = $1}
    $6 + 0 > pk {pk = $6 + 0}
    dec != "" && cap == "" && $4 + 0 >= pk && $4 + 0 > min {cap = $1}
    cap != "" && pull == "" && $6 != "-" && $6 + 0 < pk && $2 != "-" && $2 + 0 >= 6 {pull = $1}
    cap != "" && $2 + 0 == 0 && peak_seen == "" {peak_seen = 1}
    cap != "" && peak_seen == 1 && $4 + 0 <= min && back == "" {back = $1}
    END {printf "%-17s %-10s %-10s %-10s %-9s %-13s %-13s %-12s %s\n", L, p(seen), p(dec), p(cap), (pk ? pk : min), (cap != "" ? (cap - dec) "s" : "-"), (dec != "" && seen != "" ? (dec - seen) "s" : "-"), (pull != "" ? "+" pull : "no"), (back != "" ? "+" back : "-")}' "${F}"
done
