#!/usr/bin/env bash
# The honest A/B: alternate two configurations, round after round, so slow drift in the machine hits both the same way.
#   bash labs/m11/compare.sh <classes|tenants|holdback|evict> <rounds> [seconds] [first-round]
#   classes   A = router "default" (flow control off, traffic unlabelled)       B = router "flow" (flow control on, traffic labelled)
#   tenants   A = router "flow-strict" (one shared line per priority)           B = router "flow" (round robin between tenants)
#   holdback  A = router "flow"                                                 B = router "flow-holdback" (agents may fill only part of the pool)   (Deep Dive)
#   evict     A = router "flow"                                                 B = router "flow-evict" (running agent requests can be cancelled)    (Deep Dive)
# Order is A, B, A, B, ... Every run has the same arrival times (SEED 42) and its own prompts (PROMPT_SEED, a different one every round).
# Results: results/<kind>-A-N.jsonl and <kind>-B-N.jsonl. Switching the router takes about 30 s each time. The router is left on the policy of the last
# run (B): "flow" for classes and tenants, "flow-holdback" or "flow-evict" for the Deep Dive kinds. Put it back with: bash labs/m11/policy.sh flow
# Do not edit this script while it runs: bash reads a script as it goes.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
KIND="${1:?usage: bash labs/m11/compare.sh <classes|tenants|holdback|evict> <rounds> [seconds] [first-round]}"; ROUNDS="${2:?}"; SECS="${3:-50}"; FIRST="${4:-1}"
LAST=$((FIRST + ROUNDS - 1))
case "${KIND}" in
  classes) PA=default;     HA=0; PB=flow; HB=1; export AGENTS="${AGENTS-team-a:16,team-b:8}";;
  tenants) PA=flow-strict; HA=1; PB=flow; HB=1; export AGENTS="${AGENTS-team-a:20,team-b:2}"; export CHAT_RATE="${CHAT_RATE-0}";;
  holdback) PA=flow; HA=1; PB=flow-holdback; HB=1; export AGENTS="${AGENTS-team-a:16,team-b:8}";;
  evict)    PA=flow; HA=1; PB=flow-evict;    HB=1; export AGENTS="${AGENTS-team-a:16,team-b:8}";;
  *) echo "kind must be classes, tenants, holdback or evict" >&2; exit 2;;
esac
LA=""; LB=""
for i in $(seq "${FIRST}" "${LAST}"); do
  for side in A B; do
    if [ "${side}" = A ]; then P="${PA}"; H="${HA}"; OFF=0; else P="${PB}"; H="${HB}"; OFF=1; fi
    bash "${HERE}/policy.sh" "${P}" | tail -n 1
    sleep 8
    HDRS="${H}" PROMPT_SEED=$((100 + 2 * i + OFF)) bash "${HERE}/run.sh" "${KIND}-${side}-${i}" "${SECS}" 10 >/dev/null
    echo "round ${i} ${side} (${P}): done"
  done
  LA="${LA} ${KIND}-A-${i}"; LB="${LB} ${KIND}-B-${i}"
done
echo
if [ "${KIND}" = tenants ]; then bash "${HERE}/tenants.sh" ${LA} ${LB}; else bash "${HERE}/report.sh" ${LA} ${LB}; fi
