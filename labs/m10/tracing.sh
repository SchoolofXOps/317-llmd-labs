#!/usr/bin/env bash
# Switch the router's tracing on or off (a helm upgrade of the same release; the router restarts, the model servers do not).
#   bash labs/m10/tracing.sh on      starts the collector, then the default policy + policies/tracing.values.yaml
#   bash labs/m10/tracing.sh off     default policy only (the state M9's teardown leaves), then removes the collector
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; ROOT="$(dirname "${HERE}")"
ARGS=(-f "${ROOT}/opsmate-platform/gateway/router-values.yaml" -f "${ROOT}/opsmate-platform/policies/default.values.yaml")
case "${1:-}" in
  on)  ARGS+=(-f "${HERE}/policies/tracing.values.yaml")
       kubectl --context kind-opsmate apply -f "${HERE}/tracing/collector.yaml" >/dev/null
       kubectl --context kind-opsmate -n monitoring rollout status deploy/otel-collector --timeout=180s >/dev/null;;
  off) ;;
  *) echo "usage: bash labs/m10/tracing.sh on|off" >&2; exit 2;;
esac
helm --kube-context kind-opsmate -n opsmate upgrade -i opsmate oci://ghcr.io/llm-d/charts/llm-d-router-gateway --version v1.0.0 "${ARGS[@]}" --wait --timeout 300s >/dev/null
kubectl --context kind-opsmate -n opsmate rollout status deploy/opsmate-epp --timeout=180s
[ "$1" = off ] && kubectl --context kind-opsmate -n monitoring delete deploy/otel-collector svc/otel-collector cm/otel-collector-config --ignore-not-found >/dev/null
echo "router tracing is now: $1"
