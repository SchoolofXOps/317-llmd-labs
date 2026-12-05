#!/usr/bin/env bash
# Set the traffic split between the blue pool (opsmate) and the green pool (opsmate-green) on the one HTTPRoute.
#   bash labs/m12/blue-green/split.sh reset                              the route exactly as the chart makes it (blue only)
#   bash labs/m12/blue-green/split.sh <blue-weight> <green-weight>      for example 90 10, or 0 100, or 100 0
# A weight of 0 is written as 0 (the pool gets no requests). This edits a Helm-owned object by hand: see the drift step in the lab.
set -euo pipefail
if [ "${1:-}" = reset ]; then   # the route as the chart creates it: one backend, the blue pool, weight 1
  kubectl --context kind-opsmate -n opsmate patch httproute opsmate --type=json -p '[{"op":"replace","path":"/spec/rules/0/backendRefs","value":[{"group":"inference.networking.k8s.io","kind":"InferencePool","name":"opsmate","weight":1}]}]' >/dev/null
  echo "route reset to the blue pool only"; exit 0
fi
B="${1:?blue weight}"; G="${2:?green weight}"
kubectl --context kind-opsmate -n opsmate patch httproute opsmate --type=json -p "[{\"op\":\"replace\",\"path\":\"/spec/rules/0/backendRefs\",\"value\":[
 {\"group\":\"inference.networking.k8s.io\",\"kind\":\"InferencePool\",\"name\":\"opsmate\",\"weight\":${B}},
 {\"group\":\"inference.networking.k8s.io\",\"kind\":\"InferencePool\",\"name\":\"opsmate-green\",\"weight\":${G}}]}]" >/dev/null
echo "T0 $(date +%s.%N)"; echo "split blue ${B} / green ${G}"
