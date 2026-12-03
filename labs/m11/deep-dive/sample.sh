#!/usr/bin/env bash
# Sample the router's flow-control gauges once a second while a run is going. Reads port 9090 of the router through the Kubernetes API
# server's service proxy: no port-forward, nothing to clean up.
#   bash labs/m11/deep-dive/sample.sh <seconds>
# Columns: seconds since the start, pool saturation (1.00 = full), requests waiting in the router queue per priority band.
set -euo pipefail
N="${1:?usage: bash labs/m11/deep-dive/sample.sh <seconds>}"
M="/api/v1/namespaces/opsmate/services/opsmate-epp:9090/proxy/metrics"
printf '%4s %6s %6s %6s %6s\n' sec sat q100 q0 q-10
for t in $(seq 1 "${N}"); do
  kubectl --context kind-opsmate get --raw "${M}" 2>/dev/null | awk -v t="${t}" '
    /^llm_d_epp_flow_control_pool_saturation\{.*stage="effective"/ {sat = $NF}
    /^llm_d_epp_flow_control_queue_size\{/ { match($0, /priority="[-0-9]+"/); p = substr($0, RSTART + 10, RLENGTH - 11); q[p] += $NF }
    END { printf "%4d %6.2f %6d %6d %6d\n", t, sat, q["100"], q["0"], q["-10"] }'
  sleep 1
done
