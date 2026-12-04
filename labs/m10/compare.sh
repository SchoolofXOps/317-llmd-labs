#!/usr/bin/env bash
# The honest A/B: alternate the two configurations, round after round, so slow drift in the machine hits both the same way.
#   A = "base": 3 model-server replicas        B = "plus": 4 replicas (one more pod)
#   bash labs/m10/compare.sh <rounds> [requests-per-second] [seconds] [first-round-number]     default: 9 req/s, 60 s, from round 1
# Order is A, B, A, B, ... Every run has the same arrival times (SEED 42) and its own prompts (PROMPT_SEED), because the router
# remembers prompts: a repeated prompt goes back to the pod that served it, and a pod added later would see almost none of them.
# Results: results/base-N.jsonl and plus-N.jsonl. The platform is put back to 3 replicas at the end.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
ROUNDS="${1:?usage: bash labs/m10/compare.sh <rounds> [rate] [seconds] [first-round]}"; RATE="${2:-9}"; SECS="${3:-60}"; FIRST="${4:-1}"
LAST=$((FIRST + ROUNDS - 1))
set_replicas() { k scale deploy/sim --replicas="$1" >/dev/null; wait_ready "$1" 180; sleep 15; }   # 15 s: the router and Prometheus notice the change
trap 'k scale deploy/sim --replicas=3 >/dev/null 2>&1 || true; xargs kill <"${PIDFILE}" 2>/dev/null || true; rm -f "${PIDFILE}"' EXIT
bash "${HERE}/report.sh"   # the column names, once
for i in $(seq "${FIRST}" "${LAST}"); do
  for cfg in base:3:0 plus:4:1; do
    IFS=: read -r name n off <<<"${cfg}"
    set_replicas "${n}"
    PROMPT_SEED=$((100 + 2 * i + off)) MAX_TOKENS=100 bash "${HERE}/run.sh" "${name}-${i}" open "${RATE}" "${SECS}" 10 | tail -n 1
  done
done
echo
LABELS_A=""; LABELS_B=""
for i in $(seq "${FIRST}" "${LAST}"); do LABELS_A="${LABELS_A} base-${i}"; LABELS_B="${LABELS_B} plus-${i}"; done
bash "${HERE}/report.sh" ${LABELS_A} ${LABELS_B}
echo; bash "${HERE}/pods.sh" ${LABELS_A} ${LABELS_B}
