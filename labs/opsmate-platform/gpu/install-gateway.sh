#!/usr/bin/env bash
# Install the gateway layer on the GKE cluster. Same pinned versions and the SAME Gateway
# object as ../gateway/install.sh; only the kube-context handling and the values file differ.
# (../gateway/install.sh is hard-wired to the kind context, so it is not reused directly.)
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
require PROJECT_ID ZONE CLUSTER_NAME
require_gpu_context
GATEWAY_API=v1.6.2; GAIE=v1.6.2; ROUTER=v1.0.0; AGW=v1.5.0   # = ../PINS.md

kubectl apply --server-side -f "https://github.com/kubernetes-sigs/gateway-api/releases/download/${GATEWAY_API}/standard-install.yaml" >/dev/null
kubectl apply -f "https://github.com/kubernetes-sigs/gateway-api-inference-extension/releases/download/${GAIE}/v1-manifests.yaml" >/dev/null
kubectl apply -f "https://github.com/llm-d/llm-d-router/releases/download/${ROUTER}/manifests.yaml" >/dev/null
echo "CRDs installed"

helm upgrade -i -n agentgateway-system --create-namespace --version "${AGW}" \
  agentgateway-crds oci://cr.agentgateway.dev/charts/agentgateway-crds >/dev/null
helm upgrade -i -n agentgateway-system --version "${AGW}" \
  --set inferenceExtension.enabled=true --wait --timeout 300s \
  agentgateway oci://cr.agentgateway.dev/charts/agentgateway >/dev/null
echo "agentgateway ${AGW} installed"

kubectl apply -f "${HERE}/../gateway/gateway.yaml"
helm -n opsmate upgrade -i opsmate oci://ghcr.io/llm-d/charts/llm-d-router-gateway \
  --version "${ROUTER}" -f "${HERE}/router-values.yaml" --wait --timeout 300s >/dev/null
kubectl -n opsmate wait --for=condition=Programmed gateway/inference-gateway --timeout=180s
kubectl -n opsmate get inferencepool,httproute,gateway
