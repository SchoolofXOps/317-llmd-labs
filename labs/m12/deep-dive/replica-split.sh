#!/usr/bin/env bash
# With two router replicas: send N small requests through the gateway, then count, per router pod, how many different requests its log shows.
#   bash labs/m12/deep-dive/replica-split.sh [N]          (needs the router log level 4 the course uses)
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/../lib.sh"
N="${1:-60}"; MARK="$(date -u +%Y-%m-%dT%H:%M:%SZ)"
k exec loadclient -- env N="${N}" python -c '
import http.client, json, os
ok = 0
for i in range(int(os.environ["N"])):
    h = http.client.HTTPConnection("inference-gateway.opsmate.svc.cluster.local", 80, timeout=20)
    h.request("POST", "/v1/completions", json.dumps({"model": "opsmate-chat", "prompt": "split %d" % i, "max_tokens": 2}), {"content-type": "application/json"})
    r = h.getresponse(); r.read(); ok += r.status == 200
print("sent %s, answered 200: %d" % (os.environ["N"], ok))'
for p in $(k get pods -l llm-d-router-gateway=opsmate-epp -o jsonpath='{.items[*].metadata.name}'); do
  printf '%s  requests seen: %s\n' "${p}" "$(k logs "${p}" --since-time="${MARK}" | jq -r '."x-request-id" // empty' 2>/dev/null | sort -u | wc -l | tr -d ' ')"
done
