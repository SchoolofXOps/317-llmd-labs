#!/usr/bin/env bash
# Show ONE routing decision from the router's log, matched by request ID.
#   bash labs/m6/explain.sh <request-id>
# Prints: how many pods survived the filter, each scorer's raw score per pod, the router's weighted total per pod, the pod it chose.
# Needs the router flag v=4 (the lab's values set it). Read-only.
ID="${1:?usage: bash labs/m6/explain.sh <request-id>}"
LOG=$(kubectl --context kind-opsmate -n opsmate logs deploy/opsmate-epp --tail=30000 2>&1)
L=$(echo "${LOG}" | jq -R -c --arg id "${ID}" 'fromjson? | select(.["x-request-id"]==$id)' 2>/dev/null)
echo "request-id: ${ID}"
[ -n "${L}" ] || { echo "the router log has no line with this request id (a wrong id, or the log has rotated)"; exit 0; }
echo "filters kept: $(echo "${L}" | jq -r 'select(.body=="Completed running filter plugins") | .remainingEndpoints' | head -1) pod(s)"
echo "${L}" | jq -r 'select(.body=="Running filter plugin") | "filter:        \(.plugin)"' | head -3
echo "raw score per scorer (before weights):"
echo "${L}" | jq -r 'select(.body=="Calculated score") | "  \(.plugin | split("/")[0])  \(.endpoint.name | sub("-rank-0$";""))  \(.score)"'
echo "${L}" | jq -r 'select(.body=="TokenLoadScorer scoring") | "  in-flight tokens counted for \(.endpoint | split("/")[1] | sub("-rank-0$";"")): \(.tokenLoad)"'
echo "weighted total per pod (what the picker saw):"
echo "${L}" | jq -r 'select(.body=="Candidate pods for picking") | .["endpoints-weighted-score"][] | "  \(.Endpoint.Name | sub("-rank-0$";""))  \(.Score)"'
echo "picker chose: $(echo "${L}" | jq -r 'select(.body=="Completed running picker plugin successfully") | .result.TargetEndpoints[0].Endpoint.Name | sub("-rank-0$";"")' | head -1)"
