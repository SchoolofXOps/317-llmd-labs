#!/usr/bin/env bash
# Deep Dive. Standalone mode: compare the X-Inference-Pod header with the EPP's choice, N times.
#   bash labs/m5/standalone/match.sh [N]     needs a port-forward on 127.0.0.1:18081 (svc/sa-epp 18081:8081)
# Envoy writes its own x-request-id, so the client's id never reaches the EPP log.
# Requests are sent one at a time and each is compared with the LAST picker line in the EPP log.
N="${1:-6}"; RUN=$RANDOM; OK=0
for i in $(seq 1 "${N}"); do
  HDR=$(curl -si http://127.0.0.1:18081/v1/chat/completions -H 'content-type: application/json' \
    -d "{\"model\":\"opsmate-chat\",\"max_tokens\":4,\"messages\":[{\"role\":\"user\",\"content\":\"standalone ${RUN} ${i}\"}]}" \
    | tr -d '\r' | awk -F': ' 'tolower($1)=="x-inference-pod"{print $2}')
  sleep 1
  EPP=$(kubectl --context kind-opsmate -n opsmate-standalone logs deploy/sa-epp -c epp --tail=300 \
    | jq -r 'select(.body=="Completed running picker plugin successfully") | .result.TargetEndpoints[0].Endpoint.Name' | tail -1)
  [ -n "${HDR}" ] && [ "${HDR}" = "${EPP}" ] && OK=$((OK+1))
  printf 'request %s  header=%s  epp=%s\n' "${i}" "${HDR:--}" "${EPP:--}"
done
echo "match: ${OK}/${N}"
