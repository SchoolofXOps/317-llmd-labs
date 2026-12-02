#!/usr/bin/env bash
# Remove the M1 quick demo and return the `opsmate` cluster to a fresh-cluster state:
# cluster up, namespace `opsmate` exists and is EMPTY, none of the demo's cluster-wide pieces left.
# This is the state Module 3 starts from (M3 deploys the simulator replicas and the Service itself).
#
# Removes: router release, Gateway, tokenizer, the sim Deployment + Service, the agentgateway
# releases and namespace, the Gateway API / Inference Extension / llm-d CRDs and the Gateway API
# admission policy. Keeps: the kind cluster, the `opsmate` namespace, the images already pulled
# into the node (so the next install is fast).
# Scope: everything uses --context kind-opsmate. No other cluster is touched. Safe to re-run.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CTX=kind-opsmate
k() { kubectl --context "${CTX}" "$@"; }

if ! kind get clusters 2>/dev/null | grep -qx opsmate; then
  echo "cluster 'opsmate' does not exist - nothing to remove"; exit 0
fi

# 1. Workloads in the opsmate namespace. The Gateway goes first so agentgateway removes its proxy pod.
helm --kube-context "${CTX}" -n opsmate uninstall opsmate 2>/dev/null || echo "router release not installed"
k -n opsmate delete gateway inference-gateway --ignore-not-found 2>/dev/null || true   # the Gateway CRD may already be gone
k -n opsmate delete -f "${HERE}/tokenizer/render.yaml" --ignore-not-found
k -n opsmate delete -f "${HERE}/base/" --ignore-not-found

# 2. The gateway implementation (cluster-wide pieces).
helm --kube-context "${CTX}" -n agentgateway-system uninstall agentgateway 2>/dev/null || true
helm --kube-context "${CTX}" -n agentgateway-system uninstall agentgateway-crds 2>/dev/null || true
k delete namespace agentgateway-system --ignore-not-found --wait=true
for crd in $(k get crd -o name 2>/dev/null | grep -E '\.(gateway\.networking\.k8s\.io|inference\.networking\.k8s\.io|llm-d\.ai|agentgateway\.dev)$'); do
  k delete "${crd}" --ignore-not-found
done
k delete validatingadmissionpolicybinding safe-upgrades.gateway.networking.k8s.io --ignore-not-found
k delete validatingadmissionpolicy safe-upgrades.gateway.networking.k8s.io --ignore-not-found

# The router pod needs up to its 10 s termination grace period to stop. Wait for it so the listing
# below (and `labs/verify m1 teardown`, run right after this script) never sees a dying pod.
k -n opsmate wait --for=delete pod --all --timeout=90s 2>/dev/null || true
echo "--- what is left in the opsmate namespace:"
k -n opsmate get all,configmap,serviceaccount
echo "--- done. Cluster 'opsmate' is up and the namespace is clean."
