#!/usr/bin/env bash
# The rules Prometheus has loaded: recording rules (health) and alert rules (state: inactive, pending, firing), with severity.
#   bash labs/m10/alerts.sh
set -euo pipefail
printf '%-10s%-9s  %-7s  %s\n' kind state severity name
kubectl --context kind-opsmate get --raw /api/v1/namespaces/monitoring/services/prometheus-server:80/proxy/api/v1/rules \
  | jq -r '.data.groups[] | .name as $g | .rules[] | if .type == "alerting" then "alert     \(.state | (. + "        ")[0:9])  \(.labels.severity | (. + "       ")[0:7])  \(.name)" else "recording \(.health | (. + "        ")[0:9])  -       \(.name)" end'
