#!/usr/bin/env bash
# Run ONE heavy request, then 12 small ones, and count how many small ones landed on the heavy request's pod.
#   bash labs/m6/deep-dive/heavy.sh <prompt|output>
# Prints one JSON line, with the router config that was active. Needs the loadclient pod (kubectl apply -f labs/m3/client/loadclient.yaml).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
KIND="${1:?usage: bash labs/m6/deep-dive/heavy.sh <prompt|output>}"
CTX=kind-opsmate
RC="$(kubectl --context "${CTX}" -n opsmate get deploy opsmate-epp -o jsonpath='{.spec.template.spec.containers[0].args}' | jq -r '. as $a | $a[($a | index("--config-file")) + 1]')"
PODS="$(kubectl --context "${CTX}" -n opsmate get pods -l app=sim -o jsonpath='{range .items[*]}{.metadata.name}={.status.podIP}{","}{end}')"; PODS="${PODS%,}"
kubectl --context "${CTX}" -n opsmate exec -i loadclient -- python - --kind "${KIND}" --pods "${PODS}" < "${HERE}/heavy.py" \
  | jq -c --arg rc "${RC}" '{router_config: $rc} + .'
