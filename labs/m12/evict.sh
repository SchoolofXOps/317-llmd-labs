#!/usr/bin/env bash
# Ask the API server to EVICT a pod the way `kubectl drain` does (this respects a PodDisruptionBudget; `kubectl delete pod` does not).
#   bash labs/m12/evict.sh <pod>      prints "evicted" or the API server's refusal
set -euo pipefail
POD="${1:?pod name}"
OUT="$(printf '{"apiVersion":"policy/v1","kind":"Eviction","metadata":{"name":"%s","namespace":"opsmate"}}' "${POD}" \
  | kubectl --context kind-opsmate create --raw "/api/v1/namespaces/opsmate/pods/${POD}/eviction" -f - 2>&1)" || true
echo "${OUT}" | jq -r 'if .status == "Success" then "evicted" else .message end' 2>/dev/null || echo "${OUT}"
