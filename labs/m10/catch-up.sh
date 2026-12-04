#!/usr/bin/env bash
# Rebuild the end state of the M10 lab on top of the M6 end state: Prometheus with the SLO rules, Grafana with the dashboards, and
# the load client. Safe to repeat.   bash labs/m10/catch-up.sh
# (The optional inference-perf client is not rebuilt: it needs about 840 MB of downloads. The lab's optional inference-perf section creates it.)
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; ROOT="$(dirname "${HERE}")"
k() { kubectl --context kind-opsmate -n opsmate "$@"; }
bash "${ROOT}/opsmate-platform/up.sh" default >/dev/null
PROM_EXTRA_VALUES="${HERE}/prometheus-rules.values.yaml" bash "${ROOT}/opsmate-platform/monitoring/install.sh"
bash "${HERE}/grafana/install.sh"
k apply -f "${ROOT}/m3/client/loadclient.yaml"
k wait --for=condition=Ready pod/loadclient --timeout=120s
