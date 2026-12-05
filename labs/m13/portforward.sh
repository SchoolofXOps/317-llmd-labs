#!/usr/bin/env bash
# Ask one model server for its model list through a temporary kubectl port-forward (the way an engineer debugs one pod).
set -uo pipefail
kubectl --context kind-opsmate -n opsmate port-forward deploy/sim 18000:8000 >/dev/null 2>&1 &
PF=$!; trap 'kill ${PF} 2>/dev/null' EXIT
for _ in $(seq 1 20); do (exec 3<>/dev/tcp/127.0.0.1/18000) 2>/dev/null && break; sleep 0.5; done
curl -sS -m 5 http://127.0.0.1:18000/v1/models -o /dev/null -w 'port-forward to a model server: HTTP %{http_code}\n'
