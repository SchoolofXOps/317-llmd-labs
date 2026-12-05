#!/usr/bin/env bash
# Break ONE pod from the kind node, the way a real fault would: kill its process, or freeze it. Only sim pods and the gateway proxy are accepted.
# The node container is named opsmate-control-plane. Every action prints "T0 <epoch seconds>", the moment of the signal on the client pod's clock.
#   bash labs/m12/fault.sh crash <pod|busiest>     kill -9 the model server process (the container restarts by itself)
#   bash labs/m12/fault.sh freeze <pod|busiest>    SIGSTOP the process: the pod stays Running, the port stays open, nothing answers
#   bash labs/m12/fault.sh thaw <pod>              SIGCONT
#   bash labs/m12/fault.sh freeze-for <seconds> <pod|busiest>   freeze, wait, thaw (thaws even if you press Ctrl-C)
#   bash labs/m12/fault.sh crash-gateway           kill -9 the gateway proxy process (the pod is not deleted; its container restarts)
#   bash labs/m12/fault.sh leader                  print the name of the router pod that holds the leader lease (two-replica router only)
#   bash labs/m12/fault.sh crash-leader            kill -9 the router process of the leader (the pod is not deleted)
#   bash labs/m12/fault.sh delete-leader           delete the leader's pod (graceful stop)
#   bash labs/m12/fault.sh crash-router            kill -9 the router process of the first router pod (single replica, or all-active mode)
#   bash labs/m12/fault.sh busiest                 print the name of the sim pod that is serving the most requests right now
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
ACT="${1:?usage: bash labs/m12/fault.sh crash|freeze|thaw|freeze-for|crash-gateway|busiest ...}"

busiest() {
  for p in $(k get pods -l app=sim -o jsonpath='{.items[*].metadata.name}'); do
    r="$(k get --raw "/api/v1/namespaces/${NS}/pods/${p}:8000/proxy/metrics" 2>/dev/null | awk '/^vllm:num_requests_running/ {print $2; exit}')"
    echo "${r:-0} ${p}"
  done | sort -rn | head -n 1 | awk '{print $2}'
}
signal() { # signal <pod> <container> <KILL|STOP|CONT>
  docker exec "${NODE}" sh -c '
    sb=$(crictl pods --name "^'"$1"'$" --namespace '"${NS}"' -q | head -n 1); [ -n "$sb" ] || { echo "no sandbox for '"$1"'" >&2; exit 1; }
    cid=$(crictl ps --pod "$sb" --name '"$2"' -q | head -n 1); pid=$(crictl inspect --output go-template --template "{{.info.pid}}" "$cid")
    if [ -n "$pid" ] && [ "$pid" -gt 1 ]; then echo "pod '"$1"'"; echo "T0 $(date +%s.%N)"; kill -'"$3"' "$pid" && echo "sent SIG'"$3"' to pid $pid of container $cid"
    else echo "no valid pid" >&2; exit 1; fi'
}
sim_pod() { # resolve "busiest" and refuse anything that is not a sim pod
  local p="$1"; [ "${p}" = busiest ] && p="$(busiest)"
  [ "$(k get pod "${p}" -o jsonpath='{.metadata.labels.app}')" = sim ] || { echo "${p} is not a sim pod" >&2; exit 2; }
  echo "${p}"
}
leader() { k get lease epp-opsmate-opsmate.llm-d.ai -o jsonpath='{.spec.holderIdentity}' | sed 's/_.*//'; echo; }
case "${ACT}" in
  leader)        leader;;
  crash-leader)  signal "$(leader)" epp KILL;;
  delete-leader) L="$(leader)"; echo "pod ${L}"; echo "T0 $(now)"; k delete pod "${L}" --wait=false;;
  crash-router)  signal "$(k get pod -l llm-d-router-gateway=opsmate-epp -o jsonpath='{.items[0].metadata.name}')" epp KILL;;
  busiest)       busiest;;
  crash)         signal "$(sim_pod "${2:?pod name or busiest}")" sim KILL;;
  freeze)        signal "$(sim_pod "${2:?pod name or busiest}")" sim STOP;;
  thaw)          signal "$(sim_pod "${2:?pod name}")" sim CONT;;
  freeze-for)    SECS="${2:?seconds}"; POD="$(sim_pod "${3:?pod name or busiest}")"
                 trap 'signal "${POD}" sim CONT >/dev/null 2>&1 || true' EXIT
                 signal "${POD}" sim STOP; sleep "${SECS}"; signal "${POD}" sim CONT; trap - EXIT;;
  crash-gateway) signal "$(k get pod -l gateway.networking.k8s.io/gateway-name=inference-gateway -o jsonpath='{.items[0].metadata.name}')" agentgateway KILL;;
  *) echo "unknown action ${ACT}" >&2; exit 2;;
esac
