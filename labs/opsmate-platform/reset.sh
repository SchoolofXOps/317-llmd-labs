#!/usr/bin/env bash
# Put the `opsmate` namespace back to the first-lab state: 3 sim pods + a plain Service, nothing else.
# Removes: router (Helm release), Gateway, tokenizer service. Keeps: the kind cluster, the CRDs and
# agentgateway (cluster-wide pieces, cheap to keep, and re-used when you install the gateway again).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CTX=kind-opsmate
k() { kubectl --context "${CTX}" -n opsmate "$@"; }

helm --kube-context "${CTX}" -n opsmate uninstall opsmate 2>/dev/null || echo "router release not installed"
k delete gateway inference-gateway --ignore-not-found
k delete -f "${HERE}/tokenizer/render.yaml" --ignore-not-found
# Delete and re-create the sim Deployment: `kubectl apply` would keep args added by `kubectl patch`.
k delete deploy sim --ignore-not-found
k apply -f "${HERE}/base/"
k rollout status deploy/sim --timeout=300s
k get pods,svc
