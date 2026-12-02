#!/usr/bin/env bash
# Send N requests through the gateway and count which sim pod answered each one.
#   which-pod.sh [N] [PROMPT_TAG]
# Same PROMPT_TAG = byte-identical prompt every time (shows prefix stickiness).
# PROMPT_TAG "unique" = a different prompt every time (no shared prefix).
# The sim adds an "X-Inference-Pod" response header, and the gateway passes it through.
set -euo pipefail
N="${1:-12}"
TAG="${2:-A}"
PORT="${LOCAL_PORT:-18080}"
kubectl --context kind-opsmate -n opsmate port-forward svc/inference-gateway "${PORT}:80" >/dev/null 2>&1 &
PF=$!
trap 'kill ${PF} 2>/dev/null || true' EXIT
for _ in $(seq 1 30); do nc -z 127.0.0.1 "${PORT}" 2>/dev/null && break; sleep 0.5; done

# ~60 words of text: long enough to span several 16-token blocks.
prompt() { echo "Context ${1}. $(for i in $(seq 1 30); do printf '%s-%04d ' "${1}" "$i"; done)End of context ${1}."; }

for i in $(seq 1 "${N}"); do
  t="${TAG}"; [ "${TAG}" = "unique" ] && t="U${i}-${RANDOM}"
  body=$(jq -n --arg p "$(prompt "${t}")" '{model:"opsmate-chat",prompt:$p,max_tokens:4}')
  curl -s -D - -o /dev/null "http://127.0.0.1:${PORT}/v1/completions" \
    -H 'content-type: application/json' -d "${body}" | tr -d '\r' | awk -F': ' 'tolower($1)=="x-inference-pod"{print $2}'
done | sort | uniq -c | sort -rn
