#!/usr/bin/env bash
# Freeze the busiest model server and write down, second by second, what Kubernetes does about it.   (Deep Dive)
#   bash labs/m12/deep-dive/timeline.sh <label> [seconds]      default 75 s of watching; the process is thawed at the end if it is still frozen
# Output: results/<label>.timeline  (offset from the freeze, then "ready=<true|false> restarts=<n>" whenever either changes)
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/../lib.sh"
LABEL="${1:?label}"; SECS="${2:-75}"; OUT="${HERE}/../results/${LABEL}.timeline"
POD="$(bash "${HERE}/../fault.sh" busiest)"
T0="$(bash "${HERE}/../fault.sh" freeze "${POD}" | sed -n 's/^T0 //p')"
trap 'bash "${HERE}/../fault.sh" thaw "${POD}" >/dev/null 2>&1 || true' EXIT
echo "pod ${POD}"; echo "T0 ${T0}"
echo "pod ${POD}  T0 ${T0}" > "${OUT}"; last=""
END=$(( $(date +%s) + SECS ))
while [ "$(date +%s)" -lt "${END}" ]; do
  S="$(k get pod "${POD}" -o json 2>/dev/null | jq -r '"ready=\([.status.conditions[]? | select(.type=="Ready") | .status] | first // "?") restarts=\(.status.containerStatuses[0].restartCount // "?")"')"
  if [ "${S}" != "${last}" ]; then NOW="$(now)"; awk -v a="${NOW}" -v b="${T0}" -v s="${S}" 'BEGIN {printf "%6.1f s  %s\n", a - b, s}' >> "${OUT}"; last="${S}"; fi
  sleep 0.5
done
cat "${OUT}"
