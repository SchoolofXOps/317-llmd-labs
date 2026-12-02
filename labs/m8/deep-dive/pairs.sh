#!/usr/bin/env bash
# Send N long prompts and say, for each, which decode pod and which prefill pod the router chose and whether both carry the same
# revision label. Run from the repository root.   bash labs/m8/deep-dive/pairs.sh [N]
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "$(dirname "${HERE}")/lib.sh"
N="${1:-12}"; NAME="${2:-run}"; GW=$(fwd svc/inference-gateway 80); TAG="pairs-${RANDOM}"
REV=$(k get pods -l app=sim -o json | jq -c '[.items[] | {(.metadata.name): (.metadata.labels["disaggregatedset.x-k8s.io/revision"] // "none")}] | add')
main() {
for i in $(seq 1 "${N}"); do
  body=$(jq -n --arg p "$(make_prompt "pr${i}" 120)" '{model:"opsmate-chat",prompt:$p,max_tokens:2}')
  curl -s -o /dev/null -m 40 "http://127.0.0.1:${GW}/v1/completions" -H 'content-type: application/json' -H "x-request-id: ${TAG}-${i}" -d "${body}"
done
sleep 1
for i in $(seq 1 "${N}"); do epp_trace "${TAG}-${i}"; done | jq -s -r --argjson rev "${REV}" '
  map({d: (.picks[] | select(.profile=="decode") | .pod), p: ((.picks[] | select(.profile=="prefill") | .pod) // null)})
  | map(select(.p != null) | {dr: $rev[.d], pr: $rev[.p]})
  | "requests with a prefill pod: \(length)",
    "same revision on both: \(map(select(.dr == .pr)) | length)",
    "different revisions:   \(map(select(.dr != .pr)) | length)",
    "decode pods by revision: \(group_by(.dr) | map("\(.[0].dr)=\(length)") | join(" "))"'
}
RES="$(dirname "${HERE}")/results"; mkdir -p "${RES}"
main >"${RES}/dd-pairs-${NAME}.txt" 2>&1; cat "${RES}/dd-pairs-${NAME}.txt"
