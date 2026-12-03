#!/usr/bin/env bash
# Ask Prometheus one PromQL question (an instant query) through the Kubernetes API server's service proxy, so no port-forward is needed.
#   bash labs/m10/q.sh 'sum(llm_d_epp_inflight_requests)'
# Prints one line per series: the value, then its labels (job, pod, and so on).
set -euo pipefail
Q="${1:?usage: bash labs/m10/q.sh '<promql>'}"
kubectl --context kind-opsmate get --raw "/api/v1/namespaces/monitoring/services/prometheus-server:80/proxy/api/v1/query?query=$(printf %s "${Q}" | jq -sRr @uri)" \
  | jq -r 'if .status != "success" then "error: \(.error)" elif (.data.result | length) == 0 then "(no series)" else .data.result[] | "\(.value[1])  \(.metric | (if (keys | length) == 1 and has("__name__") then {name: .__name__} else del(.__name__, .instance) end) | to_entries | map("\(.key)=\(.value)") | join(" "))" end'
