#!/usr/bin/env bash
# Rebuild the end state of the M9 lab on top of the M6 end state: Prometheus, KEDA, the router policy "autoscale", the sims with a
# 30 s start-up and a readiness probe, the load client, and the guarded ScaledObject. Safe to repeat.   bash labs/m9/catch-up.sh
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; ROOT="$(dirname "${HERE}")"
k() { kubectl --context kind-opsmate -n opsmate "$@"; }
bash "${ROOT}/opsmate-platform/up.sh" default >/dev/null
bash "${ROOT}/opsmate-platform/monitoring/install.sh"
bash "${ROOT}/opsmate-platform/autoscaling/install.sh"
bash "${HERE}/policy.sh" autoscale
k patch deploy/sim --type strategic --patch-file "${HERE}/sim-coldstart.patch.yaml"
k rollout status deploy/sim --timeout=300s
k apply -f "${ROOT}/m3/client/loadclient.yaml"
k wait --for=condition=Ready pod/loadclient --timeout=120s
k apply -f "${HERE}/scaledobject-guarded.yaml"
