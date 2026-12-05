#!/usr/bin/env bash
# Roll all model-server pods three ways while the probe runs, in rotating order, round after round.
#   bash labs/m12/rollout-compare.sh <rounds> [first-round]
#   default   the Deployment as the course built it        hardened   rolling update with maxUnavailable 0, preStop sleep, liveness, quick readiness
#   recreate  strategy Recreate (every old pod stops before a new one starts)
# Results: results/rollout-<variant>-N.jsonl. The Deployment is left on the default variant. Do not edit this script while it runs.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
ROUNDS="${1:?usage: bash labs/m12/rollout-compare.sh <rounds> [first-round]}"; FIRST="${2:-1}"; LAST=$((FIRST + ROUNDS - 1))
ORDERS=("default hardened recreate" "hardened recreate default" "recreate default hardened")
LABELS=""
for i in $(seq "${FIRST}" "${LAST}"); do
  for v in ${ORDERS[$(( (i - 1) % 3 ))]}; do
    bash "${HERE}/rollout.sh" set "${v}" >/dev/null; wait_settled
    RATE=3 TOKENS=150 bash "${HERE}/event.sh" "rollout-${v}-${i}" 70 10 bash "${HERE}/rollout.sh" go >/dev/null
    echo "round ${i} ${v}: done"
  done
  for v in default hardened recreate; do LABELS="${LABELS} rollout-${v}-${i}"; done
done
bash "${HERE}/rollout.sh" set default >/dev/null; wait_settled
echo; bash "${HERE}/report.sh" ${LABELS}
