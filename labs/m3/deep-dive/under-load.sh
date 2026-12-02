#!/usr/bin/env bash
# Deep Dive helper: hold K long requests in flight on the scratch simulator (port 18300), then measure
# one more streaming request and print its TTFT and inter-token latency. Run it against a scratch
# simulator started with --mode=echo, so every request has a predictable length.
#
#   bash labs/m3/deep-dive/under-load.sh 2
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
K="${1:?usage: bash labs/m3/deep-dive/under-load.sh <requests already in flight>}"
LONG="$(python3 -c "print(' '.join(['word'] * 500))")"
PIDS=()
for ((i = 0; i < K; i++)); do
  curl -s -o /dev/null http://127.0.0.1:18300/v1/chat/completions -H 'content-type: application/json' \
    -d "{\"model\":\"opsmate-chat\",\"max_tokens\":600,\"messages\":[{\"role\":\"user\",\"content\":\"${LONG}\"}]}" &
  PIDS+=($!)
done
sleep 0.7
echo -n "already in flight: ${K}   "
python3 "${HERE}/../../m2/measure.py" --url http://127.0.0.1:18300 --model opsmate-chat --words 30 --max-tokens 100
for p in "${PIDS[@]+"${PIDS[@]}"}"; do kill "$p" 2>/dev/null || true; done
