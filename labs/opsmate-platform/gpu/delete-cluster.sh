#!/usr/bin/env bash
# Delete the whole cluster (control plane, both node pools, boot disks). Idempotent.
# Run ./uninstall.sh first so the gateway's load balancer is released cleanly.
# Afterwards ALWAYS run ./cost-guard.sh.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
require PROJECT_ID ZONE CLUSTER_NAME

if gcloud container clusters describe "${CLUSTER_NAME}" --project "${PROJECT_ID}" --zone "${ZONE}" >/dev/null 2>&1; then
  echo ">> $(date -u +%FT%TZ) deleting cluster ${CLUSTER_NAME} in ${ZONE}"
  gcloud container clusters delete "${CLUSTER_NAME}" --project "${PROJECT_ID}" --zone "${ZONE}" --quiet
else
  echo "cluster ${CLUSTER_NAME} not found in ${ZONE}: nothing to delete"
fi
rm -f "${KUBECONFIG}" && echo "removed ${KUBECONFIG}"
echo ">> now run ./cost-guard.sh"
