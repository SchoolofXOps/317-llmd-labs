#!/usr/bin/env bash
# One line per place-demo pod: its phase and, if the scheduler could not place it, the scheduler's reason.
#   bash labs/m9/placement/show.sh
kubectl --context kind-opsmate -n opsmate get pods -l app=place-demo -o json | jq -r '
  def reason: ([.status.conditions[]? | select(.type == "PodScheduled" and .status == "False") | .message] | .[0] // "") | (split(". preemption") | .[0]) // "";
  .items | sort_by(.metadata.name) | if length == 0 then "(no pods)" else .[] | "\(.metadata.name[-5:])  \(.status.phase)  \(reason)" end'
