#!/usr/bin/env bash
# Ask Prometheus one PromQL question (an instant query) from inside its own pod, so no port-forward is needed.
#   bash labs/m9/q.sh 'sum(llm_d_epp_inflight_requests)'
# Prints one line per series: the value, then its labels (job, pod, and so on).
set -euo pipefail
Q="${1:?usage: bash labs/m9/q.sh '<promql>'}"
kubectl --context kind-opsmate -n monitoring exec deploy/prometheus-server -c prometheus-server -- \
  wget -qO- "http://localhost:9090/api/v1/query?query=$(printf %s "${Q}" | jq -sRr @uri)" \
  | jq -r 'if .status != "success" then "error: \(.error)" elif (.data.result | length) == 0 then "(no series)" else .data.result[] | "\(.value[1])  \(.metric | del(.__name__, .instance) | to_entries | map("\(.key)=\(.value)") | join(" "))" end'
