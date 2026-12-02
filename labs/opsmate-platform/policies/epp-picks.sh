#!/usr/bin/env bash
# Show the router's last decisions: request id -> chosen pod and each pod's final (weighted) score.
#   epp-picks.sh [LINES_OF_LOG]      (default: last 3000 log lines, needs router flag v=4)
# Tip: send your request with  -H 'x-request-id: my-test-1'  and look for "my-test-1" here.
set -euo pipefail
kubectl --context kind-opsmate -n opsmate logs deploy/opsmate-epp --tail="${1:-3000}" | jq -c '
  select(.body=="Candidate pods for picking")
  | {req: .["x-request-id"],
     scores: (.["endpoints-weighted-score"] | map({(.Endpoint.Name): .Score}) | add)}' \
  | while read -r line; do echo "${line}"; done | tail -20
echo "--- chosen:"
kubectl --context kind-opsmate -n opsmate logs deploy/opsmate-epp --tail="${1:-3000}" | jq -c '
  select(.body=="Completed running picker plugin successfully")
  | {req: .["x-request-id"], chosen: .result.TargetEndpoints[0].Endpoint.Name}' | tail -20
