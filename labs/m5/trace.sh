#!/usr/bin/env bash
# Read the EPP's log for ONE request id and print its decision.
#   bash labs/m5/trace.sh <request-id>
# Needs the EPP flag v=4 (the lab's router values set it). Read-only.
ID="${1:?usage: trace.sh <request-id>}"
LOG=$(kubectl --context kind-opsmate -n opsmate logs deploy/opsmate-epp --tail=20000 2>&1) || {
  echo "request-id:        ${ID}"; echo "EPP logs:          cannot read them (${LOG})"; exit 0; }
LINES=$(echo "${LOG}" | jq -c --arg id "${ID}" 'select(.["x-request-id"]==$id)' 2>/dev/null)
echo "request-id:        ${ID}"
if [ -z "${LINES}" ]; then echo "EPP saw it:        NO (no log line carries this id)"; exit 0; fi
echo "EPP saw it:        yes, ${ID} has $(echo "${LINES}" | wc -l | tr -d ' ') log lines"
echo "candidates:        $(echo "${LINES}" | jq -r 'select(.body=="Completed running filter plugins") | .remainingEndpoints' | head -1)"
echo "weighted scores:   $(echo "${LINES}" | jq -c 'select(.body=="Candidate pods for picking") | .["endpoints-weighted-score"] | map({(.Endpoint.Name): .Score}) | add' | head -1)"
ERR=$(echo "${LINES}" | jq -r 'select(.severity_text=="ERROR") | .error' | head -1)
[ -n "${ERR}" ] && echo "EPP error:         ${ERR}"
echo "EPP chose:         $(echo "${LINES}" | jq -r 'select(.body=="Completed running picker plugin successfully") | .result.TargetEndpoints[0].Endpoint.Name' | head -1)"
