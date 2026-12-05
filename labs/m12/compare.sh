#!/usr/bin/env bash
# The honest A/B: alternate two ways of doing the same change, round after round, so slow drift in the machine hits both the same way.
#   bash labs/m12/compare.sh <badconfig|restart> <rounds> [first-round]
#   badconfig  a router config with a mistake is applied with `helm upgrade --atomic`
#              A = chart default strategy (Recreate)     B = RollingUpdate with maxUnavailable 0
#   queue      (Deep Dive) the router process is killed while 8 requests/s keep it saturated (needs labs/m11)
#              A = router policy default (no queue in the router)   B = router policy flow (a queue per priority in the router)
#   restart    a harmless router config change (log level) is applied with `helm upgrade --wait`
#              A = Recreate                              B = RollingUpdate with maxUnavailable 0
# Order is A, B, A, B, ... Every run uses the same arrival times (SEED 42) and the same prompts. Results: results/<kind>-A-N.jsonl, <kind>-B-N.jsonl.
# The router is left on the default policy with the Recreate strategy (the M6 end state). Do not edit this script while it runs.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
KIND="${1:?usage: bash labs/m12/compare.sh <badconfig|restart> <rounds> [first-round]}"; ROUNDS="${2:?}"; FIRST="${3:-1}"; LAST=$((FIRST + ROUNDS - 1))
ROLL="${HERE}/router-rolling.values.yaml"
case "${KIND}" in
  badconfig) SECS=100; AT=10;;
  restart)   SECS=50;  AT=10;;
  queue)     SECS=60;  AT=25;;
  *) echo "kind must be badconfig, restart or queue" >&2; exit 2;;
esac
LA=""; LB=""
for i in $(seq "${FIRST}" "${LAST}"); do
  for side in A B; do
    if [ "${side}" = A ]; then PRE=(); else PRE=("${ROLL}"); fi
    if [ "${KIND}" = queue ]; then
      if [ "${side}" = A ]; then bash "${HERE}/../m11/policy.sh" default >/dev/null 2>&1; else bash "${HERE}/../m11/policy.sh" flow >/dev/null 2>&1; fi
      wait_settled
      RATE=8 TOKENS=150 CLIENT_TIMEOUT=60 bash "${HERE}/event.sh" "${KIND}-${side}-${i}" "${SECS}" "${AT}" bash "${HERE}/fault.sh" crash-router >/dev/null
      echo "round ${i} ${side}: done"; continue
    fi
    bash "${HERE}/router.sh" ${PRE[@]+"${PRE[@]}"} >/dev/null 2>&1; wait_settled
    if [ "${KIND}" = badconfig ]; then EV=(bash "${HERE}/router.sh" --atomic --timeout 45s ${PRE[@]+"${PRE[@]}"} "${HERE}/router-bad.values.yaml")
    else EV=(bash "${HERE}/router.sh" ${PRE[@]+"${PRE[@]}"} "${HERE}/router-v3.values.yaml"); fi
    RATE=3 TOKENS=150 bash "${HERE}/event.sh" "${KIND}-${side}-${i}" "${SECS}" "${AT}" "${EV[@]}" >/dev/null
    echo "round ${i} ${side}: done  ($(grep -c . "${HERE}/results/${KIND}-${side}-${i}.event.log") lines of helm output)"
  done
  LA="${LA} ${KIND}-A-${i}"; LB="${LB} ${KIND}-B-${i}"
done
bash "${HERE}/router.sh" >/dev/null 2>&1; wait_settled
echo; bash "${HERE}/report.sh" ${LA} ${LB}
