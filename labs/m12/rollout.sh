#!/usr/bin/env bash
# Roll the model servers: put the Deployment into one of three variants, then (on request) restart every pod through a new pod template.
#   bash labs/m12/rollout.sh set <default|hardened|recreate>   apply the variant and wait until 3 pods are Ready (this itself rolls the pods)
#   bash labs/m12/rollout.sh go                                 start one rollout (an annotation changes) and wait until it is complete
# default = labs/opsmate-platform/base/sim.yaml, hardened = labs/m12/sim-hardened.yaml, recreate = labs/m12/sim-recreate.yaml
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
case "${1:?usage: bash labs/m12/rollout.sh set <variant> | go}" in
  set)
    case "${2:?variant}" in
      default)  F="${HERE}/../opsmate-platform/base/sim.yaml";;
      hardened) F="${HERE}/sim-hardened.yaml";;
      recreate) F="${HERE}/sim-recreate.yaml";;
      *) echo "variant must be default, hardened or recreate" >&2; exit 2;;
    esac
    kubectl --context "${CTX}" replace -f "${F}" >/dev/null
    k rollout status deploy/sim --timeout=300s >/dev/null
    for _ in $(seq 1 60); do [ "$(ready_sims)" = 3 ] && break; sleep 2; done
    echo "sim Deployment variant: $2 ($(ready_sims) pods Ready)";;
  go)
    k patch deploy sim --type merge -p "{\"spec\":{\"template\":{\"metadata\":{\"annotations\":{\"m12-rollout\":\"$(date +%s)\"}}}}}" >/dev/null
    k rollout status deploy/sim --timeout=300s;;
  *) echo "usage: bash labs/m12/rollout.sh set <variant> | go" >&2; exit 2;;
esac
