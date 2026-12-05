#!/usr/bin/env bash
# helm upgrade of the router release with the course's base values, the default policy and any extra values files you name.
# The model servers and the gateway are not touched.
#   bash labs/m12/router.sh [--timeout 60s] [--atomic] [extra-values.yaml ...]
# With no extra file it puts the router back on the plain default (what the M6 end state has). Helm's own output is printed.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; ROOT="$(dirname "${HERE}")"
TIMEOUT=120s; ATOMIC=""; EXTRA=()
while [ $# -gt 0 ]; do
  case "$1" in --timeout) TIMEOUT="$2"; shift 2;; --atomic) ATOMIC="--atomic"; shift;; *) EXTRA+=(-f "$1"); shift;; esac
done
exec helm --kube-context kind-opsmate -n opsmate upgrade -i opsmate oci://ghcr.io/llm-d/charts/llm-d-router-gateway --version v1.0.0 \
  -f "${ROOT}/opsmate-platform/gateway/router-values.yaml" -f "${ROOT}/opsmate-platform/policies/default.values.yaml" ${EXTRA[@]+"${EXTRA[@]}"} \
  --wait --timeout "${TIMEOUT}" ${ATOMIC}
