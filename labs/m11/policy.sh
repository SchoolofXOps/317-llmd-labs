#!/usr/bin/env bash
# Change ONLY the router policy (a helm upgrade of the same release); the model servers are left alone.
#   bash labs/m11/policy.sh <name>    name = a values file in labs/m11/policies/ or labs/opsmate-platform/policies/ (default, ...)
# The router restarts. Wait for good answers before you send load: the first requests after a restart can fail with HTTP 500.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; ROOT="$(dirname "${HERE}")"
NAME="${1:?usage: bash labs/m11/policy.sh <name>}"
F=""
for d in "${HERE}/policies" "${HERE}/deep-dive" "${ROOT}/opsmate-platform/policies"; do
  [ -f "${d}/${NAME}.values.yaml" ] && { F="${d}/${NAME}.values.yaml"; break; }
done
[ -n "${F}" ] || { echo "no values file for policy '${NAME}'" >&2; exit 2; }
OUT="$(helm --kube-context kind-opsmate -n opsmate upgrade -i opsmate oci://ghcr.io/llm-d/charts/llm-d-router-gateway --version v1.0.0 \
  -f "${ROOT}/opsmate-platform/gateway/router-values.yaml" -f "${F}" ${EXTRA_HELM_ARGS:-} --wait --timeout 300s 2>&1)" || { echo "${OUT}" >&2; exit 1; }
kubectl --context kind-opsmate -n opsmate rollout status deploy/opsmate-epp --timeout=180s
echo "router policy is now: ${NAME}"
