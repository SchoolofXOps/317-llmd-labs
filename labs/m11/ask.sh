#!/usr/bin/env bash
# One request through the gateway, from inside the loadclient pod. Settings go in front as variables:
#   OBJECTIVE=interactive FAIRNESS=team-a TTL=3s MODEL=opsmate-chat TOKENS=8 bash labs/m11/ask.sh
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
k exec -i loadclient -- env OBJECTIVE="${OBJECTIVE:-}" FAIRNESS="${FAIRNESS:-}" TTL="${TTL:-}" MODEL="${MODEL:-opsmate-chat}" TOKENS="${TOKENS:-8}" python - < "${HERE}/ask.py"
