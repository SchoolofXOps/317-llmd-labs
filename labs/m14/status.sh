#!/usr/bin/env bash
# One table: what is deployed right now, read from the cluster. Changes nothing.
#   bash labs/m14/status.sh
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
row() { printf '%-22s %s\n' "$1" "$2"; }
printf '%-22s %s\n' PART STATE
row gateway "$(k get gateway inference-gateway -o jsonpath='{.status.conditions[?(@.type=="Programmed")].status}' 2>/dev/null | sed 's/^True$/programmed/; s/^$/missing/')"
row router "$(k get deploy opsmate-epp -o jsonpath='{.status.readyReplicas}/{.spec.replicas} ready' 2>/dev/null || echo missing)"
row router-policy "$(k get deploy opsmate-epp -o json 2>/dev/null | jq -r '.spec.template.spec.containers[0].args | (index("--config-file") as $i | .[$i + 1]) // "missing"' 2>/dev/null || echo missing)"
row flow-control "$(k get configmap opsmate-epp -o json 2>/dev/null | jq -r '[.data[]] | join(" ") | if test("flowControl") then "on" else "off" end' 2>/dev/null || echo unknown)"
row model-servers "$(k get deploy sim -o jsonpath='{.status.readyReplicas}/{.spec.replicas} ready' 2>/dev/null || echo missing)"
row client-pod "$(k get pod loadclient -o jsonpath='{.status.phase}' 2>/dev/null || echo missing)"
row traffic-classes "$(k get inferenceobjectives.llm-d.ai -o name 2>/dev/null | wc -l | tr -d ' ') defined"
row prometheus "$(kubectl --context "${CTX}" -n monitoring get deploy prometheus-server -o jsonpath='{.status.readyReplicas}/{.spec.replicas} ready' 2>/dev/null || echo missing)"
row grafana "$(kubectl --context "${CTX}" -n monitoring get deploy grafana -o jsonpath='{.status.readyReplicas}/{.spec.replicas} ready' 2>/dev/null || echo missing)"
