#!/usr/bin/env bash
# Create the `opsmate` kind cluster (idempotent) and the `opsmate` namespace.
# It never changes your current kubectl context: `kind create cluster` switches it,
# so we remember the old one and put it back.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CTX=kind-opsmate

PREV_CTX="$(kubectl config current-context 2>/dev/null || true)"

if kind get clusters 2>/dev/null | grep -qx opsmate; then
  echo "cluster 'opsmate' already exists - skipping create"
else
  kind create cluster --config "${HERE}/kind-config.yaml" --wait 120s
fi

# Put the user's previous context back (if there was one).
if [ -n "${PREV_CTX}" ] && [ "${PREV_CTX}" != "${CTX}" ]; then
  kubectl config use-context "${PREV_CTX}" >/dev/null
  echo "restored current-context: ${PREV_CTX}"
fi

kubectl --context "${CTX}" create namespace opsmate --dry-run=client -o yaml \
  | kubectl --context "${CTX}" apply -f -
kubectl --context "${CTX}" get nodes
