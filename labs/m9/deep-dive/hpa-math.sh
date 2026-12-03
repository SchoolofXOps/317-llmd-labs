#!/usr/bin/env bash
# Read the same number at three points of the loop while a steady load runs, and redo the HPA's arithmetic by hand.
#   bash labs/m9/deep-dive/hpa-math.sh
# 12 clients for 50 s. At 25 s (after the HPA has decided, before the new pods are Ready) it prints: the router's in-flight sum as
# Prometheus holds it, the value KEDA serves to the HPA through the External Metrics API, the HPA's own status, and ceil(value / target).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"; . "${HERE}/lib.sh"
TARGET=3
start_load hpa-math 12 50
sleep 25
PROM="$(prom 'sum(clamp_min(llm_d_epp_inflight_requests{job="opsmate-epp"}, 0))')"
EXT="$(kubectl --context "${CTX}" get --raw '/apis/external.metrics.k8s.io/v1beta1/namespaces/opsmate/s0-prometheus?labelSelector=scaledobject.keda.sh%2Fname%3Dsim-inflight' | jq -r '.items[0].value')"
HPA="$(k get hpa keda-hpa-sim-inflight -o json | jq -r '"pods now \(.status.currentReplicas), desired \(.status.desiredReplicas), target \(.spec.metrics[0].external.target.averageValue) per pod"')"
echo "Prometheus, guarded query:      ${PROM}"
echo "KEDA external metric s0-prometheus: ${EXT}"
echo "HPA status:                     ${HPA}"
awk -v v="${PROM}" -v t="${TARGET}" 'BEGIN {d = v / t; c = (d == int(d)) ? d : int(d) + 1; printf "ceil(%s / %s) = %d\n", v, t, c}'
wait "${LOADPID}" 2>/dev/null || true
for _ in $(seq 1 60); do [ "$(k get deploy sim -o jsonpath='{.spec.replicas}')" = 3 ] && break; sleep 3; done
wait_ready 3
