#!/usr/bin/env bash
# Build the whole OpsMate platform from nothing, idempotently:
#   cluster -> sim pods -> gateway + router -> a routing policy (default: precise-prefix).
#   ./up.sh                # precise-prefix (the full "G3" state)
#   ./up.sh random         # any policy from policies/*.values.yaml
#   ./up.sh base           # stop after the first-lab state (sim pods only)
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
POLICY="${1:-precise-prefix}"
bash "${HERE}/cluster/create.sh"
kubectl --context kind-opsmate apply -f "${HERE}/base/"
kubectl --context kind-opsmate -n opsmate rollout status deploy/sim --timeout=300s
[ "${POLICY}" = base ] && exit 0
bash "${HERE}/gateway/install.sh"
bash "${HERE}/policies/switch-policy.sh" "${POLICY}"
