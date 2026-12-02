#!/usr/bin/env bash
# Remove everything the lab put INSIDE the cluster, in an order that releases cloud
# load balancers: route and gateway first, then the model server, then the controller.
# Safe to run twice. Deleting the cluster afterwards (./delete-cluster.sh) removes the rest.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
require PROJECT_ID ZONE CLUSTER_NAME
require_gpu_context

helm -n opsmate uninstall opsmate 2>/dev/null || echo "router release already gone"
kubectl -n opsmate delete gateway inference-gateway --wait=true --timeout=180s --ignore-not-found
kubectl delete -f "${HERE}/vllm.yaml" --ignore-not-found
helm -n agentgateway-system uninstall agentgateway 2>/dev/null || true
helm -n agentgateway-system uninstall agentgateway-crds 2>/dev/null || true
echo "Services of type LoadBalancer still present (should be none):"
kubectl get svc -A --field-selector spec.type=LoadBalancer
