#!/usr/bin/env bash
# The silent bypass: one pod that has NO llm-d.ai/role label (and no sidecar) sits in the pool next to the role pods.
# Sends N long prompts and compares what the router decided with what the pods did. Run from the repository root.
#   bash labs/m8/deep-dive/silent.sh [N]
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "$(dirname "${HERE}")/lib.sh"
N="${1:-16}"; GW=$(fwd svc/inference-gateway 80); TAG="silent-${RANDOM}"
main() {
before=$(bash "$(dirname "${HERE}")/counters.sh" --json)
for i in $(seq 1 "${N}"); do
  body=$(jq -n --arg p "$(make_prompt "sl${i}" 120)" '{model:"opsmate-chat",prompt:$p,max_tokens:2}')
  curl -s -D - -o /dev/null -m 40 "http://127.0.0.1:${GW}/v1/completions" -H 'content-type: application/json' -H "x-request-id: ${TAG}-${i}" -d "${body}" | tr -d '\r' | awk 'tolower($1)=="x-inference-pod:"{print $2}'
done | sed -E 's/-[a-z0-9]{5}$//' | sort | uniq -c | awk '{print "answered by " $2 ": " $1}'
sleep 1
after=$(bash "$(dirname "${HERE}")/counters.sh" --json)
for i in $(seq 1 "${N}"); do epp_trace "${TAG}-${i}"; done | jq -s -r --argjson b "${before}" --argjson a "${after}" '
  "router picked a prefill pod for:  \(map(select([.picks[].profile] | index("prefill"))) | length) of \(length) requests",
  "prefill pods actually prefilled:  \($a.totals.prefill_remote_decode - $b.totals.prefill_remote_decode)",
  "sidecars split:                   \($a.totals.sidecar_split - $b.totals.sidecar_split)"'
}
RES="$(dirname "${HERE}")/results"; mkdir -p "${RES}"
main >"${RES}/dd-silent.txt" 2>&1; cat "${RES}/dd-silent.txt"
