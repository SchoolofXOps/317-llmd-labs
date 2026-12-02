#!/usr/bin/env bash
# Build one known pool state, then send twelve traced requests whose prefix only the BUSY pod has cached.
#   bash labs/m7/tradeoff.sh <label>        e.g.  bash labs/m7/tradeoff.sh tradeoff-precise-prefix-1
# The first sim pod (by name) is the busy one. It caches the prompt, then keeps 4 requests running and 3 waiting.
# Request IDs are <label>-1 ... <label>-12; read one with  bash labs/m6/explain.sh <label>-1.  Writes labs/m7/results/<label>.json.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LABEL="${1:?usage: bash labs/m7/tradeoff.sh <label>}"
k() { kubectl --context kind-opsmate -n opsmate "$@"; }
CFG="$(k get deploy opsmate-epp -o jsonpath='{.spec.template.spec.containers[0].args}' | jq -r '. as $a | $a[($a | index("--config-file")) + 1]')"
ROW="$(k get pods -l app=sim -o json | jq -r '.items[] | select(.metadata.deletionTimestamp == null and .status.phase == "Running") | "\(.metadata.name)=\(.status.podIP)"' | sort | head -1)"
mkdir -p "${HERE}/results"
k exec -i loadclient -- python - --busy-name "${ROW%%=*}" --busy-ip "${ROW##*=}" --prefix "${LABEL}" < "${HERE}/tradeoff.py" \
  | jq --arg rc "${CFG}" --arg l "${LABEL}" '. + {label: $l, router_config: $rc}' > "${HERE}/results/${LABEL}.json"
jq -c '{label, router_config, warm_cached: .warm.cached_tokens, busy_pod_answers, other_pods_answers, cached_tokens_mean, ttft_median_SIMULATED: .ttft_seconds_SIMULATED_median}' "${HERE}/results/${LABEL}.json"
