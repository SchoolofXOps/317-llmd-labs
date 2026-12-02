#!/usr/bin/env bash
# Switch the router's scheduling policy:  switch-policy.sh <default|random|load-aware|approx-prefix|precise-prefix>
#
# How it works: each policy is a small Helm values file in this folder. We re-run
# `helm upgrade` for the router with the base values + the chosen policy file. The chart
# puts the policy into a ConfigMap and restarts only the router (EPP) pod. The model
# servers keep running, so you compare policies on the same pods.
# The EPP reads its config once at start-up - that is why a restart is needed.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(dirname "${HERE}")"
CTX=kind-opsmate
NS=opsmate
CHART=oci://ghcr.io/llm-d/charts/llm-d-router-gateway
CHART_VERSION=v1.0.0

POLICY="${1:-}"
if [ ! -f "${HERE}/${POLICY}.values.yaml" ] || [ -z "${POLICY}" ]; then
  echo "usage: $0 <default|random|load-aware|approx-prefix|precise-prefix>" >&2
  exit 2
fi

k() { kubectl --context "${CTX}" -n "${NS}" "$@"; }

if [ "${POLICY}" = "precise-prefix" ]; then
  # 1. The tokenizer service must be up BEFORE the sims start, because the sims call it.
  k apply -f "${ROOT}/tokenizer/render.yaml"
  k rollout status deploy/vllm-render --timeout=900s
  # 2. Turn on KV-cache simulation + ZMQ events on the sims (restarts the 3 sim pods).
  k patch deploy/sim --type strategic --patch-file "${HERE}/sim-kvcache.patch.yaml"
  k rollout status deploy/sim --timeout=300s
fi

# 3. Install/upgrade the router with the policy layered on top of the base values.
helm --kube-context "${CTX}" -n "${NS}" upgrade -i opsmate "${CHART}" --version "${CHART_VERSION}" \
  -f "${ROOT}/gateway/router-values.yaml" -f "${HERE}/${POLICY}.values.yaml" --wait --timeout 300s >/dev/null
k rollout status deploy/opsmate-epp --timeout=180s
echo "router policy is now: ${POLICY}"
