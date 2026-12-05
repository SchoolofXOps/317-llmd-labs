#!/usr/bin/env bash
# One canary: send a share of the traffic to green for <seconds>, then put everything back on blue. Prints T0 (the moment the share starts).
#   bash labs/m12/blue-green/canary.sh <green-weight> <seconds>        for example 10 25
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
bash "${HERE}/split.sh" $((100 - ${1:?green weight})) "${1}"
sleep "${2:?seconds}"
bash "${HERE}/split.sh" 100 0 | tail -n 1
