#!/usr/bin/env bash
# One controlled burst, watched once every 5 seconds, written to labs/m9/results/<label>.timeline.tsv and <label>.load.log.
#   bash labs/m9/burst.sh <label> <workers> <load-seconds> <settle-seconds>
#   bash labs/m9/burst.sh burst-1 24 90 120       # 24 clients for 90 s, then watch 120 s more while the load is gone
# SHOW=0 keeps the table out of the terminal (it is still saved). On the terminal the tab-separated rows are shown in 10-character columns under a header line. The router's decisions are saved to <label>.picks.jsonl.
# Columns: t = seconds since the load started; inflight = llm_d_epp_inflight_requests (Prometheus); waiting = sum of the
# model servers' vllm:num_requests_waiting; ready = sim pods Ready; want = replicas in the Deployment spec; hpa = the HPA's desired count.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
LABEL="${1:?usage: bash labs/m9/burst.sh <label> <workers> <load-seconds> <settle-seconds>}"; WORKERS="${2:?}"; LOADSEC="${3:?}"; SETTLE="${4:?}"
OUT="${HERE}/results/${LABEL}.timeline.tsv"; mkdir -p "${HERE}/results"
printf 't\tinflight\twaiting\tready\twant\thpa\n' | { if [ "${SHOW:-1}" = 1 ]; then tee "${OUT}" | expand -t 10; else cat > "${OUT}"; fi; }
# Start from a platform at rest: three Ready pods, three wanted, and an HPA (if there is one) that wants three. Otherwise the
# tail of the last run (a scale-down still in progress) leaks into this one.
for _ in $(seq 1 80); do
  HPA0="$(k get hpa -o jsonpath='{.items[0].status.desiredReplicas}' 2>/dev/null || true)"
  [ "$(ready_sims)" = 3 ] && [ "$(k get deploy sim -o jsonpath='{.spec.replicas}')" = 3 ] && { [ -z "${HPA0}" ] || [ "${HPA0}" = 3 ]; } && break
  sleep 3
done
# The router's decisions (log level v=4) are too many to read afterwards: kubelet rotates the log file at 10 MiB. Follow the log
# while the burst runs and keep only each request's candidate scores, the score of every plugin, and the winner.
RAW="$(mktemp)"
kubectl --context "${CTX}" -n "${NS}" logs -f deploy/opsmate-epp --since=1s > "${RAW}" 2>/dev/null &
LOGPID=$!; echo "${LOGPID}" >> "${PIDFILE}"
start_load "${LABEL}" "${WORKERS}" "${LOADSEC}"
T0=$(date +%s); END=$((T0 + LOADSEC + SETTLE))
while [ "$(date +%s)" -lt "${END}" ]; do
  NOW=$(date +%s)
  INF=$(prom 'sum(llm_d_epp_inflight_requests{job="opsmate-epp"})'); INF=$(rnd "${INF}")
  WAIT=$(prom 'sum(vllm:num_requests_waiting{job="sim"})'); WAIT=$(rnd "${WAIT}")
  READY=$(ready_sims); WANT=$(k get deploy sim -o jsonpath='{.spec.replicas}')
  HPA=$(k get hpa -o jsonpath='{.items[0].status.desiredReplicas}' 2>/dev/null || true)
  printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$((NOW - T0))" "${INF}" "${WAIT}" "${READY}" "${WANT}" "${HPA:--}" | { if [ "${SHOW:-1}" = 1 ]; then tee -a "${OUT}" | expand -t 10; else cat >> "${OUT}"; fi; }
  sleep 5
done
wait "${LOADPID}" 2>/dev/null || true
kill "${LOGPID}" 2>/dev/null || true
jq -c '(select(.body == "Candidate pods for picking") | {id: .["x-request-id"], t: (.timestamp | sub("\\.[0-9]+Z$"; "Z") | fromdate), cands: [.["endpoints-weighted-score"][] | {n: .Endpoint.Name, s: .Score, run: .Endpoint.RunningRequestsSize, wait: .Endpoint.WaitingQueueSize}]}),
       (select(.body == "Completed running picker plugin successfully") | {id: .["x-request-id"], win: .result.TargetEndpoints[0].Endpoint.Name}),
       (select(.body == "Calculated score") | {id: .["x-request-id"], t: (.timestamp | sub("\\.[0-9]+Z$"; "Z") | fromdate), plug: (.plugin | split("/")[0]), n: (.endpoint.name | sub("-rank-0$"; "")), s: .score})' "${RAW}" > "${HERE}/results/${LABEL}.picks.jsonl" 2>/dev/null || true
rm -f "${RAW}"
tail -n 1 "${HERE}/results/${LABEL}.load.log"
