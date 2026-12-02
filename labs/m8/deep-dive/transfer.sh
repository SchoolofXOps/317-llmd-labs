#!/usr/bin/env bash
# Change the simulated KV transfer time per prompt token on BOTH role pools and wait for the pods to restart.
#   bash labs/m8/deep-dive/transfer.sh 100us        (the lab uses 500us)
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; PD="$(dirname "${HERE}")/pd"
V="${1:?usage: bash labs/m8/deep-dive/transfer.sh <duration, for example 100us>}"
k() { kubectl --context kind-opsmate -n opsmate "$@"; }
sed "s/--kv-cache-transfer-time-per-token=500us/--kv-cache-transfer-time-per-token=${V}/" "${PD}/prefill.yaml" "${PD}/decode.yaml" | k apply -f - >/dev/null
k rollout status deploy/sim-prefill --timeout=180s >/dev/null; k rollout status deploy/sim-decode --timeout=180s >/dev/null
echo "KV transfer time per token is now ${V} on every prefill and decode pod"
