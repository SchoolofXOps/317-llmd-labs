#!/usr/bin/env bash
# One table of the runs in labs/m7/results/ whose label starts with the given words, then a summary per case.
#   bash labs/m7/report.sh load-aware approx-prefix precise-prefix
# Summary = mean of the runs and [lowest-highest]. If two cases' brackets overlap, the difference is not larger than the run-to-run noise.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/results"
printf '%-18s %-10s %-6s %-6s %-5s %-5s %-6s %-9s %-9s\n' run req/pod hit% cold pods/f maxQ fails ttft_p50 ttft_p95
for p in "$@"; do
  for f in $(ls "${p}"-[0-9]*.json 2>/dev/null | sort); do
    jq -r '[.label, (.per_pod_requests|map(.)|join("/")), (.hit_ratio*100|round), .cold_requests, .pods_per_family_mean, .max_waiting_any_pod, .errors, .ttft_seconds_SIMULATED.p50, .ttft_seconds_SIMULATED.p95] | @tsv' "$f" \
    | awk -F'\t' '{printf "%-18s %-10s %-6s %-6s %-5s %-5s %-6s %-9s %-9s\n",$1,$2,$3,$4,$5,$6,$7,$8,$9}'
  done
done
echo; echo "per case: mean of the runs [lowest-highest]"
for p in "$@"; do
  F=$(ls "${p}"-[0-9]*.json 2>/dev/null | sort || true); [ -n "${F}" ] || continue
  jq -s -r --arg n "${p}" 'def r(f): (map(f)) as $v | "\((($v|add)/($v|length)*100|round)/100) [\($v|min)-\($v|max)]";
    "\($n): runs=\(length)  hit% \(r(.hit_ratio*100|round))  cold \(r(.cold_requests))  pods/family \(r(.pods_per_family_mean))  maxQ \(r(.max_waiting_any_pod))  ttft_p95 \(r(.ttft_seconds_SIMULATED.p95))  fails \(map(.errors)|add)"' ${F}
done
