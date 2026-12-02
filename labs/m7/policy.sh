#!/usr/bin/env bash
# Change ONLY the router's policy, leaving the sims and the tokenizer service alone.
#   bash labs/m7/policy.sh <name>    name = a values file in labs/opsmate-platform/policies/ or labs/m7/policies/
# (policies/switch-policy.sh precise-prefix would also re-patch the sims with its own flags, which would undo M7's patch.)
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; ROOT="$(dirname "${HERE}")"
NAME="${1:?usage: bash labs/m7/policy.sh <name>}"
F="${ROOT}/opsmate-platform/policies/${NAME}.values.yaml"; [ -f "${F}" ] || F="${HERE}/policies/${NAME}.values.yaml"
[ -f "${F}" ] || { echo "no values file for policy '${NAME}'" >&2; exit 2; }
helm --kube-context kind-opsmate -n opsmate upgrade -i opsmate oci://ghcr.io/llm-d/charts/llm-d-router-gateway --version v1.0.0 \
  -f "${ROOT}/opsmate-platform/gateway/router-values.yaml" -f "${F}" --wait --timeout 300s >/dev/null
kubectl --context kind-opsmate -n opsmate rollout status deploy/opsmate-epp --timeout=180s
echo "router policy is now: ${NAME}"
