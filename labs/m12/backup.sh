#!/usr/bin/env bash
# Save the platform's desired state as files: the Helm values and the rendered manifests of the router release, the objects Helm does not own,
# and the image pins. Writes labs/m12/results/backup/. Everything here is also in Git (labs/opsmate-platform); the backup is what the cluster
# itself says it runs.   bash labs/m12/backup.sh
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; OUT="${HERE}/results/backup"; mkdir -p "${OUT}"
H=(helm --kube-context kind-opsmate -n opsmate); K=(kubectl --context kind-opsmate -n opsmate)
"${H[@]}" get values opsmate -a -o yaml > "${OUT}/router-values.yaml"
"${H[@]}" get manifest opsmate > "${OUT}/router-manifest.yaml"
"${K[@]}" get deploy/sim service/sim gateway/inference-gateway -o yaml > "${OUT}/sim-and-gateway.yaml"
"${H[@]}" list -A -o json | jq -r '.[] | "\(.name) \(.namespace) \(.chart)"' > "${OUT}/releases.txt"
cp "${HERE}/../opsmate-platform/PINS.md" "${OUT}/PINS.md"
ls -1 "${OUT}"
