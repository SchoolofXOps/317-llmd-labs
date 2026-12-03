#!/usr/bin/env bash
# What does a CPU signal see while the load grows? One load level, 40 seconds, CPU read from the kubelet's cadvisor counters.
#   bash labs/m9/cpu.sh <workers>
# Prints: workers, average CPU of one sim pod in millicores (counter difference over 30 s, taken during the load), requests in
# flight at the router, requests waiting inside the pods, and the client's median and p95 latency. Needs the router policy
# "autoscale", a fixed fleet (no ScaledObject) and the loadclient pod.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
W="${1:?usage: bash labs/m9/cpu.sh <workers>}"
cpu_counter() { # sum of container_cpu_usage_seconds_total of the sim containers, and how many pods
  kubectl --context "${CTX}" get --raw "/api/v1/nodes/opsmate-control-plane/proxy/metrics/cadvisor" 2>/dev/null \
    | awk '/^container_cpu_usage_seconds_total\{/ && /namespace="opsmate"/ && /container="sim"/ {s += $2; n++} END {printf "%.3f %d\n", s, n}'
}
LABEL="cpu-${W}"
if [ "${W}" -gt 0 ]; then start_load "${LABEL}" "${W}" 40; fi
sleep 8
read -r C1 N <<<"$(cpu_counter)"; T1=$(date +%s)
sleep 30
read -r C2 _ <<<"$(cpu_counter)"; T2=$(date +%s)
INF=$(rnd "$(prom 'sum(llm_d_epp_inflight_requests{job="opsmate-epp"})')"); WAIT=$(rnd "$(prom 'sum(vllm:num_requests_waiting{job="sim"})')")
wait || true
MC=$(awk -v a="${C1}" -v b="${C2}" -v n="${N}" -v t="$((T2 - T1))" 'BEGIN {printf "%.0f", (b - a) / t / n * 1000}')
SUM="no load"; [ "${W}" -gt 0 ] && SUM="$(tail -n 1 "${HERE}/results/${LABEL}.load.log" | sed 's/load-summary //')"
printf 'workers=%-3s cpu_per_pod=%sm  inflight=%s  waiting=%s  %s\n' "${W}" "${MC}" "${INF}" "${WAIT}" "${SUM}"
