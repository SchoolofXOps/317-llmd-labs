#!/usr/bin/env bash
# Render the whole platform from this repository into one file, without touching the cluster.
#   bash labs/m13/render.sh           writes labs/m13/results/platform.yaml and prints a summary
# 1. kubectl kustomize labs/m13/platform                 model servers, policies, RBAC, gateway
# 2. helm template (chart pinned by version)             the router, the pool and the route
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; ROOT="$(dirname "${HERE}")"
OUT="${HERE}/results/platform.yaml"; mkdir -p "${HERE}/results"
{
  kubectl kustomize --load-restrictor LoadRestrictionsNone "${HERE}/platform"
  echo "---"
  helm template opsmate oci://ghcr.io/llm-d/charts/llm-d-router-gateway --version v1.0.0 --namespace opsmate \
    -f "${ROOT}/opsmate-platform/gateway/router-values.yaml" -f "${ROOT}/opsmate-platform/policies/default.values.yaml" 2>/dev/null
} > "${OUT}"
echo "rendered ${OUT#"$(dirname "${ROOT}")"/}: $(grep -c '^kind:' "${OUT}") objects"
echo
printf '%-26s %s\n' KIND COUNT
grep '^kind:' "${OUT}" | sed 's/kind: //' | sort | uniq -c | awk '{printf "%-26s %s\n", $2, $1}'
echo
printf '%-9s %s\n' PINNED IMAGE
grep -E '^\s+(- )?image:' "${OUT}" | sed -E 's/.*image: *//; s/"//g' | sort -u | while read -r img; do
  case "${img}" in *@sha256:*) p=digest;; *) p=tag-only;; esac
  printf '%-9s %s\n' "${p}" "${img}"
done
