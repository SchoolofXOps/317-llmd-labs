#!/usr/bin/env bash
# Which pod answered how many requests in each run (after the warm-up). A change you wanted to test is only tested if the traffic reaches it.
#   bash labs/m10/pods.sh <label> [<label> ...]
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for L in "$@"; do
  F="${HERE}/results/${L}.jsonl"; [ -f "${F}" ] || { echo "no results for ${L}" >&2; continue; }
  printf '%-10s ' "${L}"
  jq -rs '[.[] | select(.status? == 200 and .warm == false) | .pod | split("-") | last] | group_by(.) | map("\(.[0])=\(length)") | join("  ")' "${F}"
done
