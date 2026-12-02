#!/usr/bin/env bash
# Run ONE seeded request mix against a target, from inside the cluster, and record what the pods and the client saw.
#
#   bash labs/m6/mix.sh <label> <url> [spread.py options]
#   bash labs/m6/mix.sh service-1   http://sim:8000
#   bash labs/m6/mix.sh random-1    http://inference-gateway:80
#
# It starts labs/m6/probe.py (queue sampler + one streaming probe request every half second) in the loadclient pod,
# runs the M3 client (labs/m3/spread.sh) with the same options in the foreground, stops the probe,
# and writes ONE file: labs/m6/results/<label>.json. Defaults below are this lab's load; extra options win.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(dirname "$(dirname "${HERE}")")"
LABEL="${1:?usage: bash labs/m6/mix.sh <label> <url> [spread.py options]}"
URL="${2:?usage: bash labs/m6/mix.sh <label> <url> [spread.py options]}"; shift 2
CTX=kind-opsmate
k() { kubectl --context "${CTX}" -n opsmate "$@"; }
PODS="$(k get pods -l app=sim -o jsonpath='{range .items[*]}{.metadata.name}={.status.podIP}{","}{end}')"; PODS="${PODS%,}"
mkdir -p "${HERE}/results"
# Which routing policy was active? The router's own --config-file argument says so. It is saved in the result so a run can be checked later.
ROUTER_CONFIG="$(k get deploy opsmate-epp -o jsonpath='{.spec.template.spec.containers[0].args}' | jq -r '. as $a | $a[($a | index("--config-file")) + 1]')"
k exec loadclient -- rm -f /tmp/m6-stop
k exec -i loadclient -- python - --label "${LABEL}" --url "${URL}" --pods "${PODS}" --stop-file /tmp/m6-stop \
  < "${HERE}/probe.py" > "${HERE}/results/${LABEL}.probe.tmp" &
PROBE=$!
sleep 2
# Same seed and same options for every case. Later options win, so a caller can override the defaults.
( cd "${ROOT}" && bash labs/m3/spread.sh "${LABEL}" --url "${URL}" --requests 200 --workers 24 "$@" >/dev/null )
k exec loadclient -- touch /tmp/m6-stop
wait "${PROBE}"
# spread.sh saves under labs/m3/results/. Move it so M3's folder keeps only M3 output.
jq -n --arg rc "${ROUTER_CONFIG}" --slurpfile s "${ROOT}/labs/m3/results/${LABEL}.json" --slurpfile p "${HERE}/results/${LABEL}.probe.tmp" \
  '{label: $s[0].label, url: $s[0].url, router_config: $rc, spread: $s[0], probe: $p[0]}' > "${HERE}/results/${LABEL}.json"
rm -f "${ROOT}/labs/m3/results/${LABEL}.json" "${HERE}/results/${LABEL}.probe.tmp"
jq -c '{label, ok: .spread.ok, errors: .spread.errors, per_pod: (.spread.per_pod | map_values(.requests)), max_queue: .probe.queue.max_waiting_any_pod, total_p50: .spread.client_latency_seconds_SIMULATED.p50, total_p95: .spread.client_latency_seconds_SIMULATED.p95, ttft_p50: .probe.probe.ttft_seconds_SIMULATED.p50, ttft_p95: .probe.probe.ttft_seconds_SIMULATED.p95}' "${HERE}/results/${LABEL}.json"
echo "saved labs/m6/results/${LABEL}.json"
