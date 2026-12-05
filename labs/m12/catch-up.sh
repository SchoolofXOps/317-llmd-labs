#!/usr/bin/env bash
# Rebuild what the M12 Deep Dive needs on top of the M6 end state: the platform with the router on the default policy, and the client pod.
# Safe to repeat. It does not recreate your run files.   bash labs/m12/catch-up.sh
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; ROOT="$(dirname "${HERE}")"
bash "${ROOT}/opsmate-platform/up.sh" default >/dev/null
kubectl --context kind-opsmate apply -f "${ROOT}/m3/client/loadclient.yaml" >/dev/null
kubectl --context kind-opsmate -n opsmate wait --for=condition=Ready pod/loadclient --timeout=120s >/dev/null
echo "M12 state is ready: gateway, router (default policy), three sims, client pod"
