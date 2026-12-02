#!/usr/bin/env bash
# Use the routing sidecar WITHOUT the router: ask one decode pod for an answer and tell it, in a header, which prefill pod to use.
# This is what the router's decision becomes on the wire. Run from the repository root.   bash labs/m8/direct.sh
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
D=$(role_pods decode | head -1); P=$(role_pods prefill | head -1); PIP=$(pod_ip "${P}")
PF=$(fwd "pod/${D}" 8000)
echo "decode pod:  ${D}"; echo "prefill pod: ${P} (${PIP})"
body=$(jq -n --arg p "$(make_prompt direct 120)" '{model:"opsmate-chat",prompt:$p,max_tokens:4}')
echo; echo "--- without the header: the decode pod does everything"
curl -s -i -m 30 "http://127.0.0.1:${PF}/v1/completions" -H 'content-type: application/json' -d "${body}" | tr -d '\r' | awk 'NR==1 || tolower($1)=="x-inference-pod:"'
echo; echo "--- with x-llm-d-prefiller-host-port: the sidecar asks the prefill pod first"
curl -s -i -m 30 "http://127.0.0.1:${PF}/v1/completions" -H 'content-type: application/json' -H "x-llm-d-prefiller-host-port: ${PIP}:8000" -d "${body}" | tr -d '\r' | awk 'NR==1 || tolower($1)=="x-inference-pod:"'
echo; echo "--- the prefill pod's counters"
metric "${P}" 8000 'vllm:request_success_total' | sed 's/model_name="opsmate-chat"//'
echo; echo "--- the sidecar's counters on the decode pod"
metric "${D}" 9100 'llm_d_disagg_sidecar_(requests|disagg_requests)_total'
echo; echo "--- the sidecar's log for those two requests"
k logs "${D}" -c routing-sidecar --since=30s | jq -R -r 'fromjson? | select(.severity_text == "DEBUG") | "\(.body)\(if .to then "  to=" + .to else "" end)\(if .url then "  url=" + .url else "" end)"'
