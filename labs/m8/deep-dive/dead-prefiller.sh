#!/usr/bin/env bash
# Talk to one decode pod's sidecar directly, with the prefill header pointing at an address that cannot answer. No router involved.
# Run from the repository root.   bash labs/m8/deep-dive/dead-prefiller.sh
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "$(dirname "${HERE}")/lib.sh"
D=$(role_pods decode | head -1); DIP=$(pod_ip "${D}"); PF=$(fwd "pod/${D}" 8000)
try() { # try <label> <prefiller host:port>
  local out; out=$(curl -s -o /dev/null -m 45 -w '%{http_code} in %{time_total}s' "http://127.0.0.1:${PF}/v1/completions" -H 'content-type: application/json' \
    -H "x-llm-d-prefiller-host-port: $2" -d '{"model":"opsmate-chat","prompt":"hello there friend","max_tokens":4}')
  echo "$1: HTTP ${out}"
}
main() {
try "name that does not resolve" "no-such-host.invalid:8000"
try "live pod, closed port     " "${DIP}:9999"
try "no header (control)       " ""
k logs "${D}" -c routing-sidecar --since=2m | jq -R -r 'fromjson? | select(.severity_text == "ERROR") | .body + ": " + (.error // "")' | sort | uniq -c
}
RES="$(dirname "${HERE}")/results"; mkdir -p "${RES}"
main >"${RES}/dd-dead-prefiller.txt" 2>&1; cat "${RES}/dd-dead-prefiller.txt"
