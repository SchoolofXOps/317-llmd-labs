#!/usr/bin/env bash
# Count, for the router's most recent N scheduling decisions, how many pods were still candidates after the filter.
#   bash labs/m6/decisions.sh [N]        (default 200)
# Run it right after a load run. A decision with ONE candidate has nothing to score: the filter already chose.
# Needs the router flag v=4. Read-only.
N="${1:-200}"
kubectl --context kind-opsmate -n opsmate logs deploy/opsmate-epp --tail=40000 \
  | jq -R -r 'fromjson? | select(.body=="Completed running filter plugins") | .remainingEndpoints' | tail -n "${N}" | sort | uniq -c \
  | awk '{printf "%4d decisions had %s pod(s) left after the filter\n", $1, $2}'
