#!/usr/bin/env bash
# Send the SAME prompt twice straight to the first sim pod (no router) and print what the pod reports.
#   bash labs/m7/direct.sh [tag]
# The second answer shows cached_tokens > 0 when the pod's simulated KV cache is on. Read-only apart from the two requests.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
RUN="${RUN:-$RANDOM$RANDOM}"
P=$(k get pods -l app=sim -o json | jq -r '[.items[] | select(.metadata.deletionTimestamp == null and .status.phase == "Running") | .metadata.name] | sort | .[0]')
PORT=$(fwd "pod/${P}" 8000)
echo "pod ${P}"
echo "first  request: $(post "${PORT}" "${1:-D}")"
echo "second request: $(post "${PORT}" "${1:-D}")"
