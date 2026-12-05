#!/usr/bin/env bash
# Check a router config BEFORE it goes to the real router: render the chart with your values, start a throwaway copy of the router
# (same image, same flags, your config, a different name and no traffic) and see whether it stays up. Needs helm, kubectl, jq.
#   bash labs/m12/validate.sh [extra-values.yaml ...]       exit 0 = the copy started and stayed up, exit 1 = it did not (its error is printed)
# The copy is called epp-canary. It is removed again, also when the check fails.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; ROOT="$(dirname "${HERE}")"
K=(kubectl --context kind-opsmate -n opsmate); EXTRA=()
for f in "$@"; do EXTRA+=(-f "$f"); done
RENDER="$(mktemp)"; trap 'rm -f "${RENDER}"; "${K[@]}" delete pod/epp-canary configmap/epp-canary --ignore-not-found --wait=false --grace-period=1 >/dev/null 2>&1 || true' EXIT
helm --kube-context kind-opsmate -n opsmate template opsmate oci://ghcr.io/llm-d/charts/llm-d-router-gateway --version v1.0.0 \
  -f "${ROOT}/opsmate-platform/gateway/router-values.yaml" -f "${ROOT}/opsmate-platform/policies/default.values.yaml" ${EXTRA[@]+"${EXTRA[@]}"} > "${RENDER}" 2>/dev/null
OBJS="$(kubectl --context kind-opsmate create --dry-run=client --validate=false -o json -f "${RENDER}")"
echo "${OBJS}" | jq 'select(.kind=="ConfigMap" and .metadata.name=="opsmate-epp") | {apiVersion:"v1", kind:"ConfigMap", metadata:{name:"epp-canary", namespace:"opsmate"}, data:.data}' | "${K[@]}" apply -f - >/dev/null
echo "${OBJS}" | jq 'select(.kind=="Deployment") | .spec.template.spec as $s
  | {apiVersion:"v1", kind:"Pod", metadata:{name:"epp-canary", namespace:"opsmate", labels:{app:"epp-canary"}},
     spec: ($s | .restartPolicy="Never" | .volumes[0].configMap.name="epp-canary" | .terminationGracePeriodSeconds=10)}' | "${K[@]}" apply -f - >/dev/null
for _ in $(seq 1 40); do
  PHASE="$("${K[@]}" get pod epp-canary -o jsonpath='{.status.phase}' 2>/dev/null || true)"
  [ "${PHASE}" = Failed ] && { echo "CONFIG REJECTED. The router copy stopped with:"; "${K[@]}" logs epp-canary 2>/dev/null | jq -r 'select(.severity_text=="ERROR") | .error // .msg' | sort -u | head -n 3; exit 1; }
  READY="$("${K[@]}" get pod epp-canary -o jsonpath='{.status.conditions[?(@.type=="Ready")].status}' 2>/dev/null || true)"
  [ "${READY}" = True ] && { echo "CONFIG OK. The router copy started and is Ready."; exit 0; }
  sleep 1
done
echo "CONFIG NOT CONFIRMED: the copy was neither Ready nor Failed after 40 s (phase ${PHASE:-unknown})." >&2; exit 1
