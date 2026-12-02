#!/usr/bin/env bash
# Run ONE short/long request mix against a target from inside the cluster and save labs/m8/results/<label>.json.
#   bash labs/m8/run.sh <label> <url> [mix_client.py options]
#   bash labs/m8/run.sh aggregated-1 http://inference-gateway:80
#   bash labs/m8/run.sh disagg-1 http://inference-gateway:80 --requests 120 --workers 6
# The same seed gives the same sequence of short and long requests every time; the text is new on every run.
# Needs the loadclient pod (kubectl apply -f labs/m3/client/loadclient.yaml). All latency figures are SIMULATED.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
LABEL="${1:?usage: bash labs/m8/run.sh <label> <url> [options]}"; URL="${2:?usage: bash labs/m8/run.sh <label> <url> [options]}"; shift 2
DIPS="$(for p in $(role_pods decode); do pod_ip "${p}"; done | paste -sd, -)"
CFG="$(k get deploy opsmate-epp -o jsonpath='{.spec.template.spec.containers[0].args}' | jq -r '. as $a | $a[($a | index("--config-file")) + 1]')"
FLEET="$(k get pods -l app=sim -o json | jq -c '[.items[] | select(.metadata.deletionTimestamp == null and .status.phase == "Running") | (.metadata.labels["llm-d.ai/role"] // "none")] | group_by(.) | map({(.[0]): length}) | add')"
mkdir -p "${HERE}/results"
k exec -i loadclient -- python - --label "${LABEL}" --url "${URL}" --decode-ips "${DIPS}" "$@" < "${HERE}/mix_client.py" > "${HERE}/results/${LABEL}.tmp"
jq --arg rc "${CFG}" --argjson fleet "${FLEET}" '. + {router_config: $rc, fleet: $fleet}' "${HERE}/results/${LABEL}.tmp" > "${HERE}/results/${LABEL}.json"; rm -f "${HERE}/results/${LABEL}.tmp"
jq -c '{label, ok, errors, router_config, fleet, split: .split_into_prefill_and_decode, rps: .requests_per_second, short_ttft_p50: .short.ttft_p50, long_ttft_p50: .long.ttft_p50, long_ttft_p95: .long.ttft_p95}' "${HERE}/results/${LABEL}.json"
echo "saved labs/m8/results/${LABEL}.json"
