#!/usr/bin/env bash
# Rebuild the end state of the M8 lab (router policy "pd", two prefill pods, two decode pods with the sidecar, the base sims
# scaled to zero) on top of the M6 end state. Safe to repeat.   bash labs/m8/catch-up.sh
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; ROOT="$(dirname "${HERE}")"
k() { kubectl --context kind-opsmate -n opsmate "$@"; }
bash "${ROOT}/opsmate-platform/up.sh" default >/dev/null
k patch deploy/sim --type strategic --patch-file "${HERE}/sim-per-token.patch.yaml"
k rollout status deploy/sim --timeout=180s
k apply -f "${HERE}/pd/prefill.yaml" -f "${HERE}/pd/decode.yaml"
k scale deploy/sim --replicas=0
k rollout status deploy/sim-prefill --timeout=180s
k rollout status deploy/sim-decode --timeout=180s
bash "${HERE}/policy.sh" pd
k apply -f "${ROOT}/m3/client/loadclient.yaml"
k wait --for=condition=Ready pod/loadclient --timeout=120s
