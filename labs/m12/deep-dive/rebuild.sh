#!/usr/bin/env bash
# Delete the opsmate kind cluster and build the whole platform again from the files (labs/opsmate-platform/up.sh default). Times each part.
#   bash labs/m12/deep-dive/rebuild.sh <label>        writes results/<label>.timeline
# Only the cluster named opsmate is touched. The kind node image stays in Docker, but every image the platform needs is pulled again.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; ROOT="$(dirname "$(dirname "${HERE}")")"
OUT="${HERE}/../results/${1:?label}.timeline"; : > "${OUT}"
echo "start $(uptime | sed 's/.*load averages*: //')" >> "${OUT}"
T0=$(date +%s); el() { echo $(( $(date +%s) - T0 )); }
bash "${ROOT}/opsmate-platform/cluster/destroy.sh" >/dev/null 2>&1;      echo "$(el) s  cluster deleted" >> "${OUT}"
bash "${ROOT}/opsmate-platform/cluster/create.sh" >/dev/null 2>&1;       echo "$(el) s  cluster created, node Ready" >> "${OUT}"
bash "${ROOT}/opsmate-platform/up.sh" default >/dev/null 2>&1;           echo "$(el) s  platform up (sims, gateway, router)" >> "${OUT}"
bash "${ROOT}/m12/catch-up.sh" >/dev/null 2>&1;                          echo "$(el) s  client pod Ready" >> "${OUT}"
echo "end $(uptime | sed 's/.*load averages*: //')" >> "${OUT}"; cat "${OUT}"
