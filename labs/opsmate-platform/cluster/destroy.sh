#!/usr/bin/env bash
# Delete ONLY the `opsmate` kind cluster. Other kind clusters are never touched.
set -euo pipefail
if kind get clusters 2>/dev/null | grep -qx opsmate; then
  kind delete cluster --name opsmate
else
  echo "cluster 'opsmate' does not exist - nothing to do"
fi
