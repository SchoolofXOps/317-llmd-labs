#!/usr/bin/env bash
# Install the gateway layer (idempotent). All versions are pinned here and listed in ../PINS.md.
#   1. Gateway API CRDs          (Gateway, HTTPRoute, ...)           cluster-wide
#   2. GAIE CRD                  (InferencePool)                     cluster-wide
#   3. llm-d router CRDs         (InferenceObjective, ...)           cluster-wide
#   4. agentgateway              (the proxy that understands InferencePool) in ns agentgateway-system
#   5. Gateway + the llm-d router chart (EPP + InferencePool + HTTPRoute) in ns opsmate
# The sim pods (base/) should already be running so the router finds endpoints at start-up.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CTX=kind-opsmate
GATEWAY_API=v1.6.2
GAIE=v1.6.2
ROUTER=v1.0.0
AGW=v1.5.0

kc() { kubectl --context "${CTX}" "$@"; }

kc apply --server-side -f "https://github.com/kubernetes-sigs/gateway-api/releases/download/${GATEWAY_API}/standard-install.yaml" >/dev/null
kc apply -f "https://github.com/kubernetes-sigs/gateway-api-inference-extension/releases/download/${GAIE}/v1-manifests.yaml" >/dev/null
kc apply -f "https://github.com/llm-d/llm-d-router/releases/download/${ROUTER}/manifests.yaml" >/dev/null
echo "CRDs installed"

helm --kube-context "${CTX}" upgrade -i -n agentgateway-system --create-namespace --version "${AGW}" \
  agentgateway-crds oci://cr.agentgateway.dev/charts/agentgateway-crds >/dev/null
helm --kube-context "${CTX}" upgrade -i -n agentgateway-system --version "${AGW}" \
  --set inferenceExtension.enabled=true --wait --timeout 300s \
  agentgateway oci://cr.agentgateway.dev/charts/agentgateway >/dev/null
echo "agentgateway ${AGW} installed"

kc apply -f "${HERE}/gateway.yaml"
helm --kube-context "${CTX}" -n opsmate upgrade -i opsmate oci://ghcr.io/llm-d/charts/llm-d-router-gateway \
  --version "${ROUTER}" -f "${HERE}/router-values.yaml" --wait --timeout 300s >/dev/null
kc -n opsmate wait --for=condition=Programmed gateway/inference-gateway --timeout=120s
kc -n opsmate get inferencepool,httproute,gateway
