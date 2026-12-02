#!/usr/bin/env bash
# Send N new prompts of one kind through the gateway, one at a time, and count the HTTP statuses. Run from the repository root.
#   bash labs/m8/probe.sh <short|long> [N] [name]     with a name, the answer is also saved in labs/m8/results/probe-<name>.txt
# Also prints the x-llm-d-request-dropped-reason header of a refused request, if any (the router says why it said no).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
KIND="${1:?usage: bash labs/m8/probe.sh <short|long> [N] [name]}"; N="${2:-6}"; NAME="${3:-}"
case "${KIND}" in short) W=6;; long) W=120;; *) echo "kind must be short or long" >&2; exit 2;; esac
GW=$(fwd svc/inference-gateway 80)
main() {
for i in $(seq 1 "${N}"); do
  body=$(jq -n --arg p "$(make_prompt "probe${i}" "${W}")" '{model:"opsmate-chat",prompt:$p,max_tokens:2}')
  curl -s -D - -o /dev/null -m 40 "http://127.0.0.1:${GW}/v1/completions" -H 'content-type: application/json' -d "${body}" | tr -d '\r' \
    | awk 'NR==1{s=$2} tolower($1)=="x-llm-d-request-dropped-reason:"{r=$2} END{print s, r}'
done | sort | uniq -c | awk '{printf "%s requests: HTTP %s %s\n", $1, $2, ($3 ? "(" $3 ")" : "")}'
}
mkdir -p "${HERE}/results"
if [ -n "${NAME}" ]; then main >"${HERE}/results/probe-${NAME}.txt" 2>&1; cat "${HERE}/results/probe-${NAME}.txt"; else main; fi
