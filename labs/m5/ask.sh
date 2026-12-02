#!/usr/bin/env bash
# Send ONE chat request through the gateway and print what the client sees.
#   bash labs/m5/ask.sh <request-id> [prompt]
# Prints the HTTP status, the X-Inference-Pod header (the sim adds it) and the body.
# If nothing listens on 127.0.0.1:18080 it opens a short-lived port-forward to the gateway Service.
ID="${1:?usage: ask.sh <request-id> [prompt]}"
PROMPT="${2:-Which pod answers this?}"
URL="http://127.0.0.1:${GATEWAY_PORT:-18080}"
if ! nc -z 127.0.0.1 "${GATEWAY_PORT:-18080}" 2>/dev/null; then
  kubectl --context kind-opsmate -n opsmate port-forward svc/inference-gateway "${GATEWAY_PORT:-18080}:80" >/dev/null 2>&1 &
  TMPPF=$!; trap 'kill ${TMPPF} 2>/dev/null' EXIT
  for _ in $(seq 1 20); do nc -z 127.0.0.1 "${GATEWAY_PORT:-18080}" 2>/dev/null && break; sleep 0.25; done
fi
BODY=$(jq -n --arg p "${PROMPT}" '{model:"opsmate-chat",max_tokens:6,messages:[{role:"user",content:$p}]}')
RESP=$(curl -s -i --max-time 30 "${URL}/v1/chat/completions" -H 'content-type: application/json' \
  -H "x-request-id: ${ID}" -d "${BODY}" | tr -d '\r')
echo "request-id:      ${ID}"
echo "HTTP status:     $(echo "${RESP}" | head -n 1 | awk '{print $2}')"
echo "X-Inference-Pod: $(echo "${RESP}" | awk -F': ' 'tolower($1)=="x-inference-pod"{print $2}')"
echo "body:            $(echo "${RESP}" | awk 'f{print} /^$/{f=1}' | cut -c1-200)"
