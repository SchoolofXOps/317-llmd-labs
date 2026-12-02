#!/usr/bin/env bash
# Read-only. Shows the L4 GPU quota lines for your region and what is already in use.
# Creates nothing and costs nothing.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
require PROJECT_ID REGION ZONE
check_zone_in_region

echo "== Compute Engine quotas in ${REGION} that mention L4 =="
gcloud compute regions describe "${REGION}" --project "${PROJECT_ID}" --format=json > "${TMPDIR:-/tmp}/m15-region.json"
python3 - "${TMPDIR:-/tmp}/m15-region.json" <<'PY'
import json, sys
quotas = [x for x in json.load(open(sys.argv[1]))["quotas"] if "L4" in x["metric"]]
if not quotas:
    print("NO L4 quota metric listed for this region: GPUs are probably not available here.")
for x in quotas:
    print("%-40s limit=%-6s usage=%s" % (x["metric"], x["limit"], x["usage"]))
PY

echo
echo "== Is the L4 accelerator type offered in ${ZONE}? =="
gcloud compute accelerator-types list --project "${PROJECT_ID}" \
  --filter="name=nvidia-l4 AND zone:${ZONE}" --format="table(name,zone,description)"
echo
echo "You need limit >= 1 on the L4 line. Preemptible/Spot quota is a separate line; this lab uses on-demand."
