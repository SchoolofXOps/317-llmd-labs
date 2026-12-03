#!/usr/bin/env bash
# Install Grafana into namespace `monitoring` with the OpsMate dashboards (ours and the upstream llm-d ones). Idempotent.
#   bash labs/m10/grafana/install.sh          install or update (run labs/opsmate-platform/monitoring/install.sh first)
#   bash labs/m10/grafana/install.sh remove   uninstall Grafana only; Prometheus stays
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; CTX=kind-opsmate
kc() { kubectl --context "${CTX}" "$@"; }
if [ "${1:-}" = remove ]; then
  kc -n monitoring delete deploy/grafana svc/grafana cm/grafana-provisioning cm/grafana-dashboards --ignore-not-found
  exit 0
fi
bash "${HERE}/fetch-upstream.sh" >/dev/null
# One ConfigMap holds every dashboard file. Server-side apply: the upstream files are large and a client-side apply would copy them into an annotation.
kc get ns monitoring >/dev/null 2>&1 || { echo "namespace monitoring not found: install Prometheus first (bash labs/opsmate-platform/monitoring/install.sh)" >&2; exit 1; }
kc -n monitoring create configmap grafana-dashboards --from-file="${HERE}/dashboards" --from-file="${HERE}/upstream" --dry-run=client -o yaml \
  | kc apply --server-side --force-conflicts -f - >/dev/null
EXISTED="$(kc -n monitoring get deploy grafana -o name 2>/dev/null || true)"
kc apply -f "${HERE}/grafana.yaml" >/dev/null
# A changed dashboard file needs a new pod: Grafana reads its folder at start (and every 30 s, but the kubelet syncs ConfigMap volumes slowly).
if [ -n "${EXISTED}" ]; then kc -n monitoring rollout restart deploy/grafana >/dev/null; fi
kc -n monitoring rollout status deploy/grafana --timeout=240s
echo "grafana ready: kubectl --context ${CTX} -n monitoring port-forward svc/grafana 3000:3000  (admin / opsmate-lab)"
