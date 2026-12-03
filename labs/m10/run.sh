#!/usr/bin/env bash
# One seeded benchmark run, from inside the loadclient pod. Writes labs/m10/results/<label>.jsonl (one line per request)
# and <label>.uptime (the host load average when the run started and ended), then prints one summary line.
#   bash labs/m10/run.sh <label> open   <requests-per-second> <seconds> [warmup-seconds]
#   bash labs/m10/run.sh <label> closed <workers>             <seconds> [warmup-seconds]
# Extra settings go in front as variables: SEED=7 PROMPT_SEED=9 MAX_TOKENS=80 MAXCONC=20 bash labs/m10/run.sh ...
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
LABEL="${1:?usage: bash labs/m10/run.sh <label> open|closed <rate|workers> <seconds> [warmup]}"; MODE="${2:?}"; LEVEL="${3:?}"; SECS="${4:?}"; WARM="${5:-10}"
mkdir -p "${HERE}/results"
if [ "${MODE}" = open ]; then LOAD="RATE=${LEVEL}"; else LOAD="WORKERS=${LEVEL}"; fi
# Two load figures: the Mac (uptime) and the Docker VM that runs the cluster. A run that overlaps a busy host is suspect.
vm() { docker exec opsmate-control-plane cat /proc/loadavg 2>/dev/null | cut -d' ' -f1-3 || echo "-"; }
{ echo "start  host $(uptime | sed 's/.*load averages*: //')  vm $(vm)"; } > "${HERE}/results/${LABEL}.uptime"
k exec -i loadclient -- env MODE="${MODE}" "${LOAD}" SECONDS_TOTAL="${SECS}" WARMUP="${WARM}" SEED="${SEED:-42}" PROMPT_SEED="${PROMPT_SEED:-${SEED:-42}}" MAX_TOKENS="${MAX_TOKENS:-50}" MAXCONC="${MAXCONC:-200}" TRACEPARENT="${TRACEPARENT:-}" \
  python -u - < "${HERE}/load.py" > "${HERE}/results/${LABEL}.jsonl"
{ echo "end    host $(uptime | sed 's/.*load averages*: //')  vm $(vm)"; } >> "${HERE}/results/${LABEL}.uptime"
bash "${HERE}/report.sh" "${LABEL}" | tail -n 1
