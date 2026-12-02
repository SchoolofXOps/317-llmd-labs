#!/usr/bin/env bash
# Put different parts of one prompt on different pods (directly), then ask the router about the whole prompt.
#   bash labs/m7/deep-dive/depth.sh <request-id-prefix>
# Needs the precise-prefix policy. Read the scores with  bash labs/m6/explain.sh <prefix>.
set -euo pipefail
mkdir -p "$(dirname "${BASH_SOURCE[0]}")/../results"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PODS="$(kubectl --context kind-opsmate -n opsmate get pods -l app=sim -o json | jq -r '[.items[] | select(.metadata.deletionTimestamp == null and .status.phase == "Running") | "\(.metadata.name)=\(.status.podIP)"] | sort | join(",")')"
kubectl --context kind-opsmate -n opsmate exec -i loadclient -- python - --prefix "${1:?usage: depth.sh <prefix>}" --pods "${PODS}" < "${HERE}/depth.py" | jq . | tee "${HERE}/../results/depth-${1}.json"
