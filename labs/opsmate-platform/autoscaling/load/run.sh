#!/usr/bin/env bash
# Run the seeded load client as a Job inside the cluster.
#   ./autoscaling/load/run.sh <workers> <seconds> [job-name]
# Needs the gateway: the Job calls http://inference-gateway.opsmate.svc.cluster.local.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORKERS="${1:-16}"; SECONDS_="${2:-60}"; NAME="${3:-load}"
k() { kubectl --context kind-opsmate -n opsmate "$@"; }
k create configmap load-client --from-file=load.py="${HERE}/load.py" --dry-run=client -o yaml | k apply -f - >/dev/null
k delete job "${NAME}" --ignore-not-found >/dev/null
sed -e "s/LOAD_NAME/${NAME}/" -e "s/LOAD_WORKERS/${WORKERS}/" -e "s/LOAD_SECONDS/${SECONDS_}/" "${HERE}/job.yaml" | k apply -f -
