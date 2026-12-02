#!/usr/bin/env bash
# Measure how a seeded workload spreads over the sim replicas, from INSIDE the cluster.
#
#   bash labs/m3/spread.sh <label> [spread.py options]
#   bash labs/m3/spread.sh newconn   --conn new
#   bash labs/m3/spread.sh keepalive --conn keepalive
#   bash labs/m3/spread.sh m6-random --url http://inference-gateway:80      # later modules: same client, other target
#
# Needs the `loadclient` pod (kubectl apply -f labs/m3/client/loadclient.yaml). Saves the JSON to
# labs/m3/results/<label>.json and prints it. Options after <label> go straight to spread.py:
#   --url URL  --requests N  --workers N  --conn new|keepalive  --long-fraction F  --seed S
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LABEL="${1:?usage: bash labs/m3/spread.sh <label> [spread.py options]}"; shift
CTX=kind-opsmate
PODS="$(kubectl --context "${CTX}" -n opsmate get pods -l app=sim \
  -o jsonpath='{range .items[*]}{.metadata.name}={.status.podIP}{","}{end}')"
PODS="${PODS%,}"
mkdir -p "${HERE}/results"
# The script travels over stdin, so there is nothing to keep in sync inside the pod.
kubectl --context "${CTX}" -n opsmate exec -i loadclient -- \
  python - --label "${LABEL}" --pods "${PODS}" "$@" < "${HERE}/client/spread.py" > "${HERE}/results/${LABEL}.json"
jq -c '{label, conn, workers, requests, ok, errors, pods_used, requests_max_over_mean, tokens_max_over_mean}' "${HERE}/results/${LABEL}.json"
echo "saved labs/m3/results/${LABEL}.json"
