#!/usr/bin/env bash
# Print how many requests failed (an error, or a stream cut short) summed over every run file whose name starts with the prefix, and how many run files there are.
#   bash labs/m12/count.sh <prefix>        e.g. bash labs/m12/count.sh badconfig-A   ->   "failed=424 runs=3"
# Used by labs/verify. A run file only counts when it is complete (it ends with the summary line).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; P="${1:?prefix}"; F=0; N=0
for f in "${HERE}/results/${P}"-*.jsonl "${HERE}/results/${P}".jsonl; do
  [ -f "${f}" ] || continue
  tail -n 1 "${f}" | grep -q '"summary"' || continue
  N=$((N + 1)); F=$((F + $(jq -s '[.[] | select(.t != null and (.status != 200 or (.done | not)))] | length' "${f}")))
done
echo "failed=${F} runs=${N}"
