#!/usr/bin/env bash
# Delete one model-server pod while requests are in flight on it, and count what the clients see.
#   bash labs/m9/drain.sh <label>                                   a normal delete (SIGTERM, 30 s to finish)
#   DRAIN_ARGS="--grace-period=0 --force" bash labs/m9/drain.sh <label>   the pod is removed at once, as a node loss would do
# 12 clients send long answers (300 tokens, about 6 s each); after 10 s the busiest sim pod is deleted. Prints ONE line: the pod, how
# long it took to disappear, the client's totals and the HTTP statuses that were not 200. Then it waits for three Ready pods.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
LABEL="${1:?usage: bash labs/m9/drain.sh <label>}"
wait_ready 3
MAX_TOKENS=300 start_load "${LABEL}" 12 45
sleep 10
# Pick the Ready pod that is running the most requests right now (read from the pods' own metrics, through the API server), so the
# delete really cuts answers in half. A pod that is Running but not Ready is still loading its model and has no requests.
VICTIM=""; RUNNING=-1
for P in $(k get pods -l app=sim -o json | jq -r '.items[] | select(.metadata.deletionTimestamp == null) | select(any(.status.conditions[]?; .type == "Ready" and .status == "True")) | .metadata.name'); do
  R="$(k get --raw "/api/v1/namespaces/${NS}/pods/${P}:8000/proxy/metrics" 2>/dev/null | awk '/^vllm:num_requests_running/ {print int($NF)}' | head -n 1)"
  if [ "${R:-0}" -gt "${RUNNING}" ]; then VICTIM="${P}"; RUNNING="${R:-0}"; fi
done
T1=$(date +%s)
k delete pod "${VICTIM}" --wait=true ${DRAIN_ARGS:-} >/dev/null 2>&1
GONE=$(( $(date +%s) - T1 ))
wait "${LOADPID}" 2>/dev/null || true
BAD="$(awk '!/^load-/ && $2 != 200 {c[$2]++} END {for (s in c) printf "%s x%d ", s, c[s]}' "${HERE}/results/${LABEL}.load.log")"
echo "${LABEL}: deleted ...${VICTIM: -5} (${RUNNING} running), gone after ${GONE} s, $(tail -n 1 "${HERE}/results/${LABEL}.load.log" | sed 's/load-summary //'), not-200: ${BAD:-none}"
wait_ready 3
