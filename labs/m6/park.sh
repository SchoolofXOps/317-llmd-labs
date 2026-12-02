#!/usr/bin/env bash
# Build one known pool state and send twelve traced requests through the gateway.
#   bash labs/m6/park.sh <prefix>        e.g.  bash labs/m6/park.sh before
# The first sim pod (by name) is the "busy" one: it is given 7 long requests directly, so it queues 3.
# Request IDs are <prefix>-1 ... <prefix>-12. Read each decision with  bash labs/m6/explain.sh <prefix>-1
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PREFIX="${1:?usage: bash labs/m6/park.sh <prefix>}"
CTX=kind-opsmate
ROUTER_CONFIG="$(kubectl --context "${CTX}" -n opsmate get deploy opsmate-epp -o jsonpath='{.spec.template.spec.containers[0].args}' | jq -r '. as $a | $a[($a | index("--config-file")) + 1]')"
ROW="$(kubectl --context "${CTX}" -n opsmate get pods -l app=sim -o jsonpath='{range .items[*]}{.metadata.name}={.status.podIP}{"\n"}{end}' | sort | head -1)"
kubectl --context "${CTX}" -n opsmate exec -i loadclient -- \
  python - --busy-name "${ROW%%=*}" --busy-ip "${ROW##*=}" --prefix "${PREFIX}" < "${HERE}/park.py" \
  | jq -c --arg rc "${ROUTER_CONFIG}" '{router_config: $rc, busy_pod, answers: (.answers | map(.pod[-5:])), busy_pod_answers, other_pods_answers}'
