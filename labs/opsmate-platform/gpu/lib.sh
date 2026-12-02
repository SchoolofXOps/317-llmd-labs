#!/usr/bin/env bash
# Shared helpers for the M15 GPU scripts. Source this file; do not run it.
#
# Design rule: NOTHING here has a default for project, region, zone or cluster name.
# A script that can create billable resources must be told, every time, exactly where.
# Nothing in this folder has been run by the course team (see planning/lab-tests/m15.md).

require() {
  local missing=0 v
  for v in "$@"; do
    if [ -z "${!v:-}" ]; then echo "ERROR: environment variable $v is not set" >&2; missing=1; fi
  done
  [ "$missing" -eq 0 ] || { echo "Set them first, for example:  export $1=<value>" >&2; exit 2; }
}

# Zone must live in the region you named, so the quota check and the cluster agree.
check_zone_in_region() {
  case "${ZONE}" in
    "${REGION}"-*) ;;
    *) echo "ERROR: ZONE=${ZONE} is not inside REGION=${REGION}" >&2; exit 2 ;;
  esac
}

# Anything that creates billable resources must be confirmed in the environment.
confirm_billing() {
  if [ "${I_UNDERSTAND_THIS_BILLS:-}" != "yes" ]; then
    echo "ERROR: this script creates billable cloud resources." >&2
    echo "Read the lab's cost section, then re-run with:  export I_UNDERSTAND_THIS_BILLS=yes" >&2
    exit 2
  fi
}

# A dedicated kubeconfig file, so this lab never edits ~/.kube/config
# and your kind contexts (opsmate) are not touched.
export KUBECONFIG="${KUBECONFIG_GPU:-$HOME/.kube/opsmate-gpu.yaml}"

gke_context() { echo "gke_${PROJECT_ID}_${ZONE}_${CLUSTER_NAME}"; }

# Refuse to run kubectl-based steps against anything but the GKE cluster of this lab.
require_gpu_context() {
  local cur; cur="$(kubectl config current-context 2>/dev/null || true)"
  if [ "${cur}" != "$(gke_context)" ]; then
    echo "ERROR: current kubectl context is '${cur}', expected '$(gke_context)'" >&2
    echo "Run: export KUBECONFIG=${KUBECONFIG}; gcloud container clusters get-credentials ..." >&2
    exit 2
  fi
}
