#!/usr/bin/env bash
# Download the upstream llm-d dashboards at the v1.0.0 tag into labs/m10/grafana/upstream/ and check each file's sha256.
# Nothing is sent to the server except the file name. Safe to repeat.   bash labs/m10/grafana/fetch-upstream.sh
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; DIR="${HERE}/upstream"; mkdir -p "${DIR}"
BASE=https://raw.githubusercontent.com/llm-d/llm-d/v1.0.0/guides/recipes/observability/grafana/dashboards
while read -r sum name; do
  [ -f "${DIR}/${name}" ] || curl -fsSL --max-time 60 -o "${DIR}/${name}" "${BASE}/${name}"
  got="$(shasum -a 256 "${DIR}/${name}" | cut -d' ' -f1)"
  [ "${got}" = "${sum}" ] || { echo "sha256 mismatch for ${name}: got ${got}, want ${sum}" >&2; rm -f "${DIR}/${name}"; exit 1; }
  echo "ok  ${name}"
done <<'LIST'
c8cf0b4088e42ddc9b423bf3c292c05f765ee907f29a24d5b6601f57cda8a2c9 llm-d-vllm-overview.json
9f8465255fb32e0985a3c109642c5074740353a3252fdb0e0009f28cc42697b5 llm-d-router.json
27b3e2c5d818157e79c2859c8cd1f236327c87925aa4da6cd7cc2be99c13207f llm-d-failure-saturation-dashboard.json
66de658dc5cbb0e6a004efb77b190d36ec0c95f57810a63cd3a55409358f238c llm-d-diagnostic-drilldown-dashboard.json
0fedafd98d4a151f930a2dc1c7a3d49a7ef58afe082726002d88a703f8ca0d84 llm-d-performance-kv-cache.json
LIST
