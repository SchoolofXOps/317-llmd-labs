#!/usr/bin/env bash
# Is the precise prefix-cache path healthy? One fresh prompt, three questions, one JSON line.
#   bash labs/m7/diagnose.sh <label>        writes labs/m7/results/diagnose-<label>.json
# 1. warm a NEW prompt on the first sim pod directly (the only way the router can learn of it is the pod's events);
# 2. ask the router for the same prompt and read its score for every pod;
# 3. report how far the router's index counters moved (admissions = events it ingested, lookup_hits = blocks it matched).
# Also counts "Failed to connect subscriber socket" lines in the router log. Needs the router's flag v=4.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${HERE}/lib.sh"
LABEL="${1:?usage: bash labs/m7/diagnose.sh <label>}"
mkdir -p "${HERE}/results"
RUN="$RANDOM$RANDOM"
ctr() { curl -s "http://127.0.0.1:${MP}/metrics" | awk -v n="llm_d_epp_kv_cache_index_$1_total" '$1==n{print $2}' | head -1; }
MP=$(fwd svc/opsmate-epp 9090)
A0=$(ctr admissions); L0=$(ctr lookup_requests); H0=$(ctr lookup_hits)
P=$(k get pods -l app=sim -o json | jq -r '[.items[] | select(.metadata.deletionTimestamp == null and .status.phase == "Running") | .metadata.name] | sort | .[0]')
WARM=$(post "$(fwd "pod/${P}" 8000)" Z); sleep 3
ASK=$(post "$(fwd svc/inference-gateway 80)" Z); sleep 1
SCORES=$(k logs deploy/opsmate-epp --tail=2000 | jq -R -s -c '[split("\n")[] | fromjson? | select(.body=="Candidate pods for picking")] | last | .["endpoints-weighted-score"] | map({(.Endpoint.Name | sub("-rank-0$";"")): .Score}) | add // {}')
ERRS=$(k logs deploy/opsmate-epp | grep -c 'Failed to connect subscriber socket' || true)
jq -n -c --arg label "${LABEL}" --arg warm "${WARM}" --arg ask "${ASK}" --argjson scores "${SCORES}" \
  --argjson a "$(( $(ctr admissions) - A0 ))" --argjson l "$(( $(ctr lookup_requests) - L0 ))" --argjson h "$(( $(ctr lookup_hits) - H0 ))" --argjson e "${ERRS}" \
  '{label: $label, warmed_pod: ($warm | capture("pod=(?<p>[^ ]+)").p), chosen_pod: ($ask | capture("pod=(?<p>[^ ]+)").p),
    cached_tokens_on_chosen: ($ask | capture("cached_tokens=(?<c>[0-9]+)").c | tonumber),
    scores: $scores, top_score: ($scores | [.[]] | max), events_ingested: $a, lookups: $l, blocks_matched: $h, subscriber_connect_errors: $e}' | tee "${HERE}/results/diagnose-${LABEL}.json"
