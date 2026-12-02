#!/usr/bin/env bash
# Print the router's log lines for ONE request in the order they were written, one per step.
#   bash labs/m6/deep-dive/cycle.sh <request-id>
# Needs the router flag v=4. Read-only. Lines about the same step are folded together.
ID="${1:?usage: bash labs/m6/deep-dive/cycle.sh <request-id>}"
kubectl --context kind-opsmate -n opsmate logs deploy/opsmate-epp --tail=30000 \
  | jq -R -r --arg id "${ID}" 'fromjson? | select(.["x-request-id"]==$id)
      | select(.body | test("^(EPP received|LLM request assembled|Before running|Running (filter|scorer|picker|PreRequest)|Candidate pods|Completed running (picker|PreRequest)|Request handled|Running profile handler, ProcessResults|HandleResponseBody)"))
      | "\(.timestamp[11:26])  \(.body)\(if .plugin then "  [" + (.plugin | split("/")[0]) + "]" else "" end)"'
