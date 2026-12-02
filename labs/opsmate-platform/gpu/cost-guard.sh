#!/usr/bin/env bash
# Lists every billable thing in the project that this lab can leave behind.
# READ-ONLY. Exit 0 = nothing found. Exit 1 = something is still there (and probably billing).
# Run it after delete-cluster.sh, and again the next day: some load balancer pieces vanish late.
# It lists the whole project, so use a dedicated project or read the output with care.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
require PROJECT_ID
found=0

section() {  # title, then the gcloud command (as args) listing names
  local title="$1"; shift
  local out; out="$("$@" 2>&1)"
  if [ -n "${out}" ]; then
    echo "!! ${title}"; echo "${out}" | sed 's/^/     /'; found=1
  else
    echo "ok ${title}: none"
  fi
}
P=(--project "${PROJECT_ID}")
section "GKE clusters"            gcloud container clusters list "${P[@]}" --format="value(name,location,status)"
section "VM instances (GKE nodes)" gcloud compute instances list "${P[@]}" --format="value(name,zone,machineType.basename(),status)"
section "Persistent disks"        gcloud compute disks list "${P[@]}" --format="value(name,zone,sizeGb)"
section "Forwarding rules (load balancers)" gcloud compute forwarding-rules list "${P[@]}" --format="value(name,region,IPAddress)"
section "Reserved/static IP addresses" gcloud compute addresses list "${P[@]}" --format="value(name,region,address,status)"
section "Target pools"            gcloud compute target-pools list "${P[@]}" --format="value(name,region)"
section "Backend services"        gcloud compute backend-services list "${P[@]}" --format="value(name)"
section "Cloud routers / NAT"     gcloud compute routers list "${P[@]}" --format="value(name,region)"
section "Disk snapshots"          gcloud compute snapshots list "${P[@]}" --format="value(name,diskSizeGb)"

echo
if [ "${found}" -eq 0 ]; then
  echo "RESULT: nothing billable found by this list. Billing data lags: check the Billing report tomorrow too."
else
  echo "RESULT: resources remain. Delete what this lab created, then run this script again."
fi
exit "${found}"
