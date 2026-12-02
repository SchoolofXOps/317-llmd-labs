#!/usr/bin/env bash
# Send one long prompt and print what the decode pod's sidecar sent to the prefill pod and to the simulator behind it.
# Needs the sidecar at TRACE level (labs/m8/pd/sidecar-trace.patch.yaml). The prompt text is cut out of the bodies.
#   bash labs/m8/deep-dive/wire.sh
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "$(dirname "${HERE}")/lib.sh"
GW=$(fwd svc/inference-gateway 80)
main() {
body=$(jq -n --arg p "$(make_prompt wire 120)" '{model:"opsmate-chat",prompt:$p,max_tokens:4}')
curl -s -o /dev/null -m 40 "http://127.0.0.1:${GW}/v1/completions" -H 'content-type: application/json' -H 'x-request-id: wire-1' -d "${body}"
sleep 1
for p in $(role_pods decode); do
  k logs "${p}" -c routing-sidecar --since=20s | jq -R -c 'fromjson? | select(.body | test("prefill request|Prefill request|received prefiller|sending request to decoder|using P/D"; "i"))
    | {step: .body, to: (.to // null), body: ((.http_body // null) | if . != null and . != "" then (fromjson? | del(.prompt)) else null end)}' | sed "s/^/${p##*-}  /"
done
}
RES="$(dirname "${HERE}")/results"; mkdir -p "${RES}"
main >"${RES}/dd-wire.txt" 2>&1; cat "${RES}/dd-wire.txt"
