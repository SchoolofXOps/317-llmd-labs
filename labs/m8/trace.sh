#!/usr/bin/env bash
# Send ONE request through the gateway and show where each phase ran. Run from the repository root.
#   bash labs/m8/trace.sh <short|long|repeat-long> [request-id]
#   short        a prompt of about 20 tokens
#   long         a prompt of about 300 tokens, never seen before
#   repeat-long  the same long prompt twice in a row (the second request is the interesting one)
# Four views of the same request: the response header (decode pod), the router's decisions (EPP log, by request id),
# the sidecar's log on that decode pod, and the prefill pods' counters before and after.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
KIND="${1:?usage: bash labs/m8/trace.sh <short|long|repeat-long> [request-id]}"; ID="${2:-m8-trace-${RANDOM}}"
GW=$(fwd svc/inference-gateway 80)
case "${KIND}" in short) WORDS=6;; long|repeat-long) WORDS=120;; *) echo "kind must be short, long or repeat-long" >&2; exit 2;; esac
SALT="${RANDOM}${RANDOM}"; export SALT
send() { # send <id>  -> prints "status pod prompt_tokens"
  local body resp
  body=$(jq -n --arg p "$(make_prompt trace "${WORDS}")" '{model:"opsmate-chat",prompt:$p,max_tokens:4}')
  resp=$(curl -s -i -m 60 "http://127.0.0.1:${GW}/v1/completions" -H 'content-type: application/json' -H "x-request-id: $1" -d "${body}" | tr -d '\r')
  echo "$(echo "${resp}" | head -n 1 | awk '{print $2}') pod=$(echo "${resp}" | awk -F': ' 'tolower($1)=="x-inference-pod"{print $2}') prompt_tokens=$(echo "${resp}" | tail -n 1 | jq -r '.usage.prompt_tokens // "?"')"
}
main() {
before=$(bash "${HERE}/counters.sh" --json)
[ "${KIND}" = repeat-long ] && { echo "first request  (${ID}-a): $(send "${ID}-a")"; ID="${ID}-b"; }
echo "request        (${ID}): $(send "${ID}")"
sleep 1
echo; echo "router decisions for ${ID}:"
epp_trace "${ID}" | jq .
after=$(bash "${HERE}/counters.sh" --json)
echo; echo "the counters before and after (prefill pods, and the decode sidecars):"
jq -n --argjson b "${before}" --argjson a "${after}" '{prefilled_for_others_before: $b.totals.prefill_remote_decode, prefilled_for_others_after: $a.totals.prefill_remote_decode, sidecar_split_before: $b.totals.sidecar_split, sidecar_split_after: $a.totals.sidecar_split}'
}
mkdir -p "${HERE}/results"; OUT="${HERE}/results/trace-${KIND}.txt"
main >"${OUT}" 2>&1; cat "${OUT}"
