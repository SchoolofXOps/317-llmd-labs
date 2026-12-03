#!/usr/bin/env bash
# One seeded run of the two-class workload, from inside the loadclient pod. Writes labs/m11/results/<label>.jsonl (one line per attempt)
# and <label>.uptime (the host and VM load average at the start and the end), then prints the report for the run.
#   bash labs/m11/run.sh <label> [seconds] [warmup-seconds]
# Settings go in front as variables (defaults in brackets):
#   HDRS=1 (label the traffic)  CHAT_RATE=2  AGENTS=team-a:16,team-b:8  AGENT_TOKENS=150  AGENT_TTL=  RETRIES=3  SEED=42  PROMPT_SEED=<SEED>
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
LABEL="${1:?usage: bash labs/m11/run.sh <label> [seconds] [warmup]}"; SECS="${2:-60}"; WARM="${3:-10}"
mkdir -p "${HERE}/results"
vm() { docker exec opsmate-control-plane cat /proc/loadavg 2>/dev/null | cut -d' ' -f1-3 || echo "-"; }
{ echo "start  host $(uptime | sed 's/.*load averages*: //')  vm $(vm)"; } > "${HERE}/results/${LABEL}.uptime"
k exec -i loadclient -- env SECONDS_TOTAL="${SECS}" WARMUP="${WARM}" SEED="${SEED:-42}" PROMPT_SEED="${PROMPT_SEED:-${SEED:-42}}" HDRS="${HDRS:-1}" SESSION="${SESSION:-0}" \
  CHAT_RATE="${CHAT_RATE:-2}" CHAT_TOKENS="${CHAT_TOKENS:-40}" AGENTS="${AGENTS-team-a:16,team-b:8}" AGENT_TOKENS="${AGENT_TOKENS:-150}" AGENT_START="${AGENT_START:-0}" \
  AGENT_TTL="${AGENT_TTL:-}" RETRIES="${RETRIES:-3}" RETRY_WAIT="${RETRY_WAIT:-1}" python -u - < "${HERE}/load.py" > "${HERE}/results/${LABEL}.jsonl"
{ echo "end    host $(uptime | sed 's/.*load averages*: //')  vm $(vm)"; } >> "${HERE}/results/${LABEL}.uptime"
bash "${HERE}/report.sh" "${LABEL}"
