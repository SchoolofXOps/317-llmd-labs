#!/usr/bin/env bash
# Install KEDA 2.21.1 into namespace `keda` on the opsmate cluster. Idempotent.
#   ./autoscaling/install.sh          install or upgrade
#   ./autoscaling/install.sh remove   uninstall
# The chart is downloaded from KEDA's chart repository and checked against the sha256 in PINS.md
# before it is installed. The three images are pinned by digest in keda-values.yaml.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CTX=kind-opsmate
NS=keda
VERSION=2.21.1
CHART_SHA=76b45621e48e18c9872cdc0c46295e4cbac1236fd379d06bca38ef91d8fb883e   # PINS.md

if [ "${1:-}" = remove ]; then
  helm --kube-context "${CTX}" -n "${NS}" uninstall keda 2>/dev/null || echo "keda not installed"
  kubectl --context "${CTX}" delete namespace "${NS}" --ignore-not-found
  exit 0
fi

TMP="$(mktemp -d)"; trap 'rm -rf "${TMP}"' EXIT
curl -fsSL -o "${TMP}/keda.tgz" "https://kedacore.github.io/charts/keda-${VERSION}.tgz"
GOT="$( (shasum -a 256 "${TMP}/keda.tgz" 2>/dev/null || sha256sum "${TMP}/keda.tgz") | awk '{print $1}')"
if [ "${GOT}" != "${CHART_SHA}" ]; then
  echo "chart sha256 mismatch: got ${GOT}, want ${CHART_SHA}" >&2; exit 1
fi

helm --kube-context "${CTX}" upgrade -i keda "${TMP}/keda.tgz" \
  --namespace "${NS}" --create-namespace -f "${HERE}/keda-values.yaml" --wait --timeout 300s >/dev/null
for d in keda-operator keda-operator-metrics-apiserver keda-admission-webhooks; do
  kubectl --context "${CTX}" -n "${NS}" rollout status "deploy/${d}" --timeout=180s
done
