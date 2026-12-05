#!/usr/bin/env bash
# Run ONE shared-prefix request mix against a target from inside the cluster and save labs/m7/results/<label>.json.
#   bash labs/m7/run.sh <label> <url> [prefix_client.py options]
#   bash labs/m7/run.sh load-aware-1 http://inference-gateway:80
#   bash labs/m7/run.sh hot-precise-1 http://inference-gateway:80 --hot 0.6
# The same seed gives the same sequence of prompt families every time; the text is new on every run.
# Needs the loadclient pod (kubectl apply -f labs/m3/client/loadclient.yaml). All latency figures are SIMULATED.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LABEL="${1:?usage: bash labs/m7/run.sh <label> <url> [options]}"; URL="${2:?usage: bash labs/m7/run.sh <label> <url> [options]}"; shift 2
k() { kubectl --context kind-opsmate -n opsmate "$@"; }
PODS="$(k get pods -l app=sim -o json | jq -r '[.items[] | select(.metadata.deletionTimestamp == null and .status.phase == "Running") | "\(.metadata.name)=\(.status.podIP)"] | join(",")')"
CFG="$(k get deploy opsmate-epp -o jsonpath='{.spec.template.spec.containers[0].args}' | jq -r '. as $a | $a[($a | index("--config-file")) + 1]')"
mkdir -p "${HERE}/results"
k exec -i loadclient -- python - --label "${LABEL}" --url "${URL}" --pods "${PODS}" "$@" < "${HERE}/prefix_client.py" > "${HERE}/results/${LABEL}.tmp"
jq --arg rc "${CFG}" '. + {router_config: $rc, finished_at: (now | floor)}' "${HERE}/results/${LABEL}.tmp" > "${HERE}/results/${LABEL}.json"; rm -f "${HERE}/results/${LABEL}.tmp"
jq -c '{label, ok, errors, router_config, per_pod: (.per_pod_requests | map(.)), hit_ratio, cold_requests, pods_per_family_mean, maxQ: .max_waiting_any_pod, ttft_p50: .ttft_seconds_SIMULATED.p50, ttft_p95: .ttft_seconds_SIMULATED.p95}' "${HERE}/results/${LABEL}.json"
echo "saved labs/m7/results/${LABEL}.json"
