#!/usr/bin/env bash
# One table of the runs in labs/m8/results/ whose label starts with the given words, then a summary per case.
#   bash labs/m8/report.sh aggregated disagg
# Summary = mean of the runs and [lowest-highest]. If two cases' brackets overlap, the difference is not larger than the run-to-run noise.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/results"
printf '%-21s %-5s %-6s %-9s %-9s %-9s %-9s %-9s\n' run fails split sh_p50 lg_p50 lg_p95 rps lg_tot50
for p in "$@"; do
  for f in $(ls "${p}"-[0-9]*.json 2>/dev/null | sort); do
    jq -r '[.label, .errors, (.split_into_prefill_and_decode // 0), .short.ttft_p50, .long.ttft_p50, .long.ttft_p95, .requests_per_second, .long.total_p50] | @tsv' "$f" \
    | awk -F'\t' '{printf "%-21s %-5s %-6s %-9s %-9s %-9s %-9s %-9s\n",$1,$2,$3,$4,$5,$6,$7,$8}'
  done
done
echo; echo "per case: mean of the runs [lowest-highest]   (sh = short prompts, lg = long prompts, TTFT in simulated seconds)"
for p in "$@"; do
  F=$(ls "${p}"-[0-9]*.json 2>/dev/null | sort || true); [ -n "${F}" ] || continue
  jq -s -r --arg n "${p}" 'def r(f): (map(f)) as $v | "\((($v|add)/($v|length)*1000|round)/1000) [\($v|min)-\($v|max)]";
    "\($n): runs=\(length)  split \(r(.split_into_prefill_and_decode // 0))  short_ttft_p50 \(r(.short.ttft_p50))  long_ttft_p50 \(r(.long.ttft_p50))  long_ttft_p95 \(r(.long.ttft_p95))  req/s \(r(.requests_per_second))  fails \(map(.errors)|add)"' ${F}
done
