#!/usr/bin/env bash
# Deep Dive helper: (re)create ONE throwaway simulator pod with the flags you pass, and open a
# port-forward to it on localhost:18300.
#
#   bash labs/m3/deep-dive/scratch.sh --time-to-first-token=500ms --inter-token-latency=10ms
#
# The pod is named sim-scratch and labelled app=sim-scratch, so the `sim` Service (selector app=sim)
# never sends traffic to it, and your three real replicas are not touched. Re-running replaces it.
# `bash labs/m3/deep-dive/scratch.sh stop` removes the pod and the port-forward.
set -euo pipefail
CTX=kind-opsmate
IMAGE='ghcr.io/llm-d/llm-d-inference-sim:v1.2.0@sha256:9992453829c0dea8d120b8e0322bb0e4237cbb3c6d9ea3bdce060410c40c91c9'
PIDFILE="${TMPDIR:-/tmp}/m3-scratch-pf.pid"
if [ -f "${PIDFILE}" ]; then kill "$(cat "${PIDFILE}")" 2>/dev/null || true; rm -f "${PIDFILE}"; fi
kubectl --context "${CTX}" -n opsmate delete pod sim-scratch --ignore-not-found --now >/dev/null
[ "${1:-}" = stop ] && { echo "sim-scratch removed"; exit 0; }
kubectl --context "${CTX}" -n opsmate run sim-scratch --image="${IMAGE}" --labels=app=sim-scratch \
  --restart=Never --env=POD_NAME=sim-scratch --env=POD_NAMESPACE=opsmate --env=POD_IP=10.0.0.1 -- --model=opsmate-chat --port=8000 "$@" >/dev/null
kubectl --context "${CTX}" -n opsmate wait --for=condition=Ready pod/sim-scratch --timeout=30s >/dev/null 2>&1 || true
sleep 3   # a simulator that rejects its flags is Ready for a moment, then exits
if [ "$(kubectl --context "${CTX}" -n opsmate get pod sim-scratch -o jsonpath='{.status.phase}')" != Running ]; then
  echo "sim-scratch is not running. Its log says:" >&2
  kubectl --context "${CTX}" -n opsmate logs sim-scratch --tail=5 >&2 || true
  exit 1
fi
kubectl --context "${CTX}" -n opsmate port-forward pod/sim-scratch 18300:8000 >/dev/null 2>&1 &
echo $! > "${PIDFILE}"
for _ in $(seq 1 40); do nc -z 127.0.0.1 18300 2>/dev/null && break; sleep 0.25; done
echo "sim-scratch up on http://127.0.0.1:18300 with: $*"
