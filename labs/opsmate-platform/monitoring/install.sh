#!/usr/bin/env bash
# Install Prometheus into namespace `monitoring` on the opsmate cluster. Idempotent: run it again any time.
#   ./monitoring/install.sh          install or upgrade
#   ./monitoring/install.sh remove   uninstall (frees about 100 MiB; M10 needs it again)
#   PROM_EXTRA_VALUES="a.yaml b.yaml" ./monitoring/install.sh   also apply more values files (M10 adds recording and alert rules)
# Self-contained: needs only helm + kubectl and the kind-opsmate context.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CTX=kind-opsmate
NS=monitoring
CHART=oci://ghcr.io/prometheus-community/charts/prometheus
VERSION=29.36.2
CHART_DIGEST=sha256:26503341a6fe4a4c929ca15e65698219fd4f545dc49d7d53b0c0c3131e236653   # PINS.md

if [ "${1:-}" = remove ]; then
  helm --kube-context "${CTX}" -n "${NS}" uninstall prometheus 2>/dev/null || echo "prometheus not installed"
  kubectl --context "${CTX}" delete namespace "${NS}" --ignore-not-found
  exit 0
fi

# Refuse a chart whose manifest digest differs from PINS.md.
TMP="$(mktemp -d)"; trap 'rm -rf "${TMP}"' EXIT
GOT="$(helm pull "${CHART}" --version "${VERSION}" -d "${TMP}" 2>&1 | awk '/^Digest:/{print $2}')"
if [ "${GOT}" != "${CHART_DIGEST}" ]; then
  echo "chart digest mismatch: got '${GOT}', want ${CHART_DIGEST}" >&2; exit 1
fi

EXTRA=""; for f in ${PROM_EXTRA_VALUES:-}; do EXTRA="${EXTRA} -f ${f}"; done
helm --kube-context "${CTX}" upgrade -i prometheus "${TMP}/prometheus-${VERSION}.tgz" \
  --namespace "${NS}" --create-namespace -f "${HERE}/prometheus-values.yaml" ${EXTRA} --wait --timeout 300s >/dev/null
kubectl --context "${CTX}" -n "${NS}" rollout status deploy/prometheus-server --timeout=180s
echo "prometheus ready: http://prometheus-server.${NS}.svc.cluster.local:80 (inside the cluster)"
