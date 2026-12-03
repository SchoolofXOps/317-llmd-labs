#!/usr/bin/env bash
# Set the number of model-server replicas, wait until exactly that many are Ready, then wait 15 s so the router and Prometheus notice.
#   bash labs/m10/replicas.sh 4
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
N="${1:?usage: bash labs/m10/replicas.sh <n>}"
k scale deploy/sim --replicas="${N}" >/dev/null
wait_ready "${N}" 180
sleep 15
echo "sim replicas: ${N} Ready"
