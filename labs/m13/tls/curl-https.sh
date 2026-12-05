#!/usr/bin/env bash
# One request to the gateway over HTTPS through a temporary port-forward.   curl-https.sh trusted|untrusted
# The port-forward is stopped when the script ends.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; CRT="$(dirname "${HERE}")/results/gateway.crt"
kubectl --context kind-opsmate -n opsmate port-forward svc/inference-gateway 8443:443 >/dev/null 2>&1 &
PF=$!; trap 'kill ${PF} 2>/dev/null' EXIT
for _ in $(seq 1 20); do (exec 3<>/dev/tcp/127.0.0.1/8443) 2>/dev/null && break; sleep 0.5; done
ARGS=(--resolve opsmate.example.test:8443:127.0.0.1)
[ "${1:-trusted}" = trusted ] && ARGS+=(--cacert "${CRT}")
curl -sS "${ARGS[@]}" https://opsmate.example.test:8443/v1/completions -H 'content-type: application/json' \
  -d '{"model":"opsmate-chat","prompt":"hello over tls","max_tokens":3}' -o /dev/null \
  -w 'HTTP %{http_code}, certificate check %{ssl_verify_result} (0 = trusted), %{scheme}\n'
