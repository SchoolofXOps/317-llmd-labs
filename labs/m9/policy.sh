#!/usr/bin/env bash
# Change ONLY the router policy (a helm upgrade of the same release); the model servers are left alone.
#   bash labs/m9/policy.sh <name>    name = a values file in labs/m9/policies/, labs/m8/policies/, labs/m7/policies/ or labs/opsmate-platform/policies/
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; ROOT="$(dirname "${HERE}")"
NAME="${1:?usage: bash labs/m9/policy.sh <name>}"
F=""
for d in "${HERE}/policies" "${ROOT}/m8/policies" "${ROOT}/m7/policies" "${ROOT}/opsmate-platform/policies"; do
  [ -f "${d}/${NAME}.values.yaml" ] && { F="${d}/${NAME}.values.yaml"; break; }
done
[ -n "${F}" ] || { echo "no values file for policy '${NAME}'" >&2; exit 2; }
helm --kube-context kind-opsmate -n opsmate upgrade -i opsmate oci://ghcr.io/llm-d/charts/llm-d-router-gateway --version v1.0.0 \
  -f "${ROOT}/opsmate-platform/gateway/router-values.yaml" -f "${F}" --wait --timeout 300s >/dev/null
kubectl --context kind-opsmate -n opsmate rollout status deploy/opsmate-epp --timeout=180s
echo "router policy is now: ${NAME}"
