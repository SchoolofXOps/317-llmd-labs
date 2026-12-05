#!/usr/bin/env bash
# Install or remove ONLY the KServe LLMInferenceService CRDs (the schema). No KServe controller is installed.
#   kserve-crd.sh install | remove
# The chart file is downloaded from the KServe v0.21.0 release and checked against the sha256 pinned in labs/opsmate-platform/PINS.md.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; OUT="$(dirname "${HERE}")/results"; mkdir -p "${OUT}"
FILE="${OUT}/helm-chart-kserve-llmisvc-crd-v0.21.0.tgz"
SHA=be27803c432cb8db70f1c9c1f72ee8f6d14eaa74393df572212b41f603db081e
case "${1:-}" in
  install)
    [ -s "${FILE}" ] || curl -sSL -o "${FILE}" "https://github.com/kserve/kserve/releases/download/v0.21.0/helm-chart-kserve-llmisvc-crd-v0.21.0.tgz"
    (cd "${OUT}" && echo "${SHA}  $(basename "${FILE}")" | (shasum -a 256 -c - 2>/dev/null || sha256sum -c -))
    helm --kube-context kind-opsmate upgrade -i kserve-llmisvc-crd "${FILE}" --namespace kserve-crd --create-namespace >/dev/null
    kubectl --context kind-opsmate get crd | grep -E '^NAME|kserve.io' | awk '{print $1}'
    ;;
  remove)
    helm --kube-context kind-opsmate uninstall kserve-llmisvc-crd --namespace kserve-crd --ignore-not-found >/dev/null 2>&1 || helm --kube-context kind-opsmate uninstall kserve-llmisvc-crd --namespace kserve-crd >/dev/null 2>&1 || true
    kubectl --context kind-opsmate delete namespace kserve-crd --ignore-not-found >/dev/null
    echo "KServe CRDs removed: $(kubectl --context kind-opsmate get crd -o name | grep -c kserve.io || true) left"
    ;;
  *) echo "usage: kserve-crd.sh install|remove" >&2; exit 2;;
esac
