#!/usr/bin/env bash
# Print one table of the runs in labs/m6/results/, then one summary line per case.
#   bash labs/m6/report.sh                          every run
#   bash labs/m6/report.sh service-a random-a       only the labels that start with these words, in this order
# Label pattern: <case>-<load>-<run>, for example random-a-2 (case random, load a, run 2).
# A summary line shows the mean of the runs and, in brackets, the lowest and highest run. If the brackets of two cases overlap,
# the difference between them is not larger than the run-to-run noise. Every latency is SIMULATED.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${HERE}/results"
if [ "$#" -eq 0 ]; then set -- ""; fi
printf '%-16s %-10s %-15s %-5s %-5s %-8s %-8s %-9s %-9s\n' run req/pod tok/pod maxQ fails tot_p50 tot_p95 ttft_p50 ttft_p95
for p in "$@"; do
  for f in $(ls "${p}"*.json 2>/dev/null | grep -v '^park-' | sort); do
    jq -r '[.label, (.spread.per_pod|map(.requests)|join("/")), (.spread.per_pod|map(.generation_tokens)|join("/")),
            .probe.queue.max_waiting_any_pod, (.spread.errors + .probe.probe.errors),
            .spread.client_latency_seconds_SIMULATED.p50, .spread.client_latency_seconds_SIMULATED.p95,
            .probe.probe.ttft_seconds_SIMULATED.p50, .probe.probe.ttft_seconds_SIMULATED.p95] | @tsv' "$f" \
    | awk -F'\t' '{printf "%-16s %-10s %-15s %-5s %-5s %-8s %-8s %-9s %-9s\n",$1,$2,$3,$4,$5,$6,$7,$8,$9}'
  done
done
echo
echo "per case: mean of the runs [lowest-highest]"
for p in "$@"; do
  FILES=$(ls "${p}"*.json 2>/dev/null | grep -v '^park-' | sort || true)
  [ -n "${FILES}" ] || continue
  jq -s -r --arg name "${p:-all}" '
    def r(f): (map(f)) as $v | "\((($v|add)/($v|length)*100|round)/100) [\($v|min)-\($v|max)]";
    "\($name): runs=\(length)  maxQ \(r(.probe.queue.max_waiting_any_pod))  ttft_p95 \(r(.probe.probe.ttft_seconds_SIMULATED.p95))  tot_p95 \(r(.spread.client_latency_seconds_SIMULATED.p95))  fails \(map(.spread.errors + .probe.probe.errors)|add)"' ${FILES}
done
