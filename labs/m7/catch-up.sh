#!/usr/bin/env bash
# Rebuild the end state of the M7 lab (precise prefix-cache routing) on top of the M6 Teardown state. Safe to repeat.
#   bash labs/m7/catch-up.sh
# = platform on the default policy  ->  tokenizer service  ->  sims with KV cache + events  ->  router policy precise-prefix.
# Slow only the first time: the tokenizer image is about 825 MB.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; ROOT="$(dirname "${HERE}")"
k() { kubectl --context kind-opsmate -n opsmate "$@"; }
bash "${ROOT}/opsmate-platform/up.sh" default >/dev/null
k apply -f "${ROOT}/opsmate-platform/tokenizer/render.yaml"
k rollout status deploy/vllm-render --timeout=900s
k patch deploy/sim --type strategic --patch-file "${HERE}/sim-m7.patch.yaml"
k rollout status deploy/sim --timeout=300s
bash "${HERE}/policy.sh" precise-prefix
k apply -f "${ROOT}/m3/client/loadclient.yaml"
k wait --for=condition=Ready pod/loadclient --timeout=120s
