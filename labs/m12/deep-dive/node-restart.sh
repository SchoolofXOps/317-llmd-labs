#!/usr/bin/env bash
# Restart the kind node container (Docker's `docker restart` on opsmate-control-plane, nothing else) and time how long each layer takes to come back.
#   bash labs/m12/deep-dive/node-restart.sh <label>      writes results/<label>.timeline and prints it
# Times are seconds from the restart command. A layer counts as back when: the API server answers /readyz; all three sims are Ready; the router
# Deployment is Ready; the gateway is Programmed; and three requests in a row through the gateway return HTTP 200.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/../lib.sh"
LABEL="${1:?label}"; OUT="${HERE}/../results/${LABEL}.timeline"; : > "${OUT}"
loadline start >> "${OUT}"
T0=$(date +%s); el() { echo $(( $(date +%s) - T0 )); }
docker restart "${NODE}" >/dev/null
api=0; sims=0; router=0; gw=0; good=0
for _ in $(seq 1 400); do
  if [ "${api}" = 0 ] && kubectl --context "${CTX}" get --raw /readyz >/dev/null 2>&1; then api=1; echo "$(el) s  API server answers" >> "${OUT}"; fi
  if [ "${api}" = 1 ]; then
    if [ "${sims}" = 0 ] && [ "$(ready_sims 2>/dev/null || echo 0)" = 3 ]; then sims=1; echo "$(el) s  three sims Ready" >> "${OUT}"; fi
    if [ "${router}" = 0 ] && [ "$(k get deploy opsmate-epp -o jsonpath='{.status.readyReplicas}' 2>/dev/null)" = 1 ]; then router=1; echo "$(el) s  router Ready" >> "${OUT}"; fi
    if [ "${gw}" = 0 ] && [ "$(k get gateway inference-gateway -o jsonpath='{.status.conditions[?(@.type=="Programmed")].status}' 2>/dev/null)" = True ]; then gw=1; echo "$(el) s  gateway Programmed" >> "${OUT}"; fi
    if [ "${sims}" = 1 ] && [ "${router}" = 1 ] && [ "${gw}" = 1 ] && k get pod loadclient >/dev/null 2>&1; then
      if k exec loadclient -- python -c 'import http.client,json,sys
c=http.client.HTTPConnection("inference-gateway.opsmate.svc.cluster.local",80,timeout=5)
c.request("POST","/v1/completions",json.dumps({"model":"opsmate-chat","prompt":"hi","max_tokens":2}),{"content-type":"application/json"})
sys.exit(0 if c.getresponse().status==200 else 1)' >/dev/null 2>&1; then good=$((good + 1)); else good=0; fi
      if [ "${good}" -ge 3 ]; then echo "$(el) s  three requests in a row answered 200" >> "${OUT}"; break; fi
    fi
  fi
  sleep 2
done
loadline end >> "${OUT}"; cat "${OUT}"
