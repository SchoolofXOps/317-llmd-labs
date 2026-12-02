#!/usr/bin/env bash
# Create a zonal GKE Standard cluster: one small CPU node (router, gateway) plus
# one GPU node pool with exactly one NVIDIA L4 (g2-standard-4). BILLS MONEY from the moment it runs.
# Written from Google's GKE GPU docs; NOT run by the course team. See planning/lab-tests/m15.md.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
require PROJECT_ID REGION ZONE CLUSTER_NAME
check_zone_in_region
confirm_billing

echo ">> $(date -u +%FT%TZ) creating cluster ${CLUSTER_NAME} in ${ZONE} (project ${PROJECT_ID})"
gcloud container clusters create "${CLUSTER_NAME}" \
  --project "${PROJECT_ID}" --zone "${ZONE}" \
  --release-channel regular \
  --num-nodes 1 --machine-type e2-standard-4 --disk-size 50

echo ">> $(date -u +%FT%TZ) adding the GPU node pool (1 node, 1 x nvidia-l4)"
gcloud container node-pools create gpu-pool \
  --project "${PROJECT_ID}" --zone "${ZONE}" --cluster "${CLUSTER_NAME}" \
  --machine-type g2-standard-4 \
  --accelerator type=nvidia-l4,count=1,gpu-driver-version=latest \
  --num-nodes 1 --disk-size 100 \
  --node-locations "${ZONE}"

echo ">> fetching credentials into ${KUBECONFIG} (not your default kubeconfig)"
gcloud container clusters get-credentials "${CLUSTER_NAME}" --project "${PROJECT_ID}" --zone "${ZONE}"
kubectl get nodes -L cloud.google.com/gke-accelerator
echo ">> $(date -u +%FT%TZ) done. The meter is running. Delete with ./delete-cluster.sh when finished."
