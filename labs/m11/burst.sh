#!/usr/bin/env bash
# A short burst from two tenants through the gateway, from inside the loadclient pod (see burst.py).
#   N=40 TENANTS=team-a,team-b bash labs/m11/burst.sh
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
k exec -i loadclient -- env N="${N:-40}" TENANTS="${TENANTS:-team-a,team-b}" python - < "${HERE}/burst.py"
