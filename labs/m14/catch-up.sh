#!/usr/bin/env bash
# Put the cluster back to the M6 end state: router on the default policy, three plain model servers, no tokenizer service, no client pod,
# no monitoring, no traffic classes. This is the Teardown of the lab. Safe to repeat.   bash labs/m14/catch-up.sh
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; ROOT="$(dirname "${HERE}")"; . "${HERE}/lib.sh"
bash "${ROOT}/m10/grafana/install.sh" remove >/dev/null 2>&1 || true
bash "${ROOT}/opsmate-platform/monitoring/install.sh" remove >/dev/null 2>&1 || true
k delete -f "${ROOT}/m11/objectives.yaml" --ignore-not-found >/dev/null
k delete pod loadclient --ignore-not-found >/dev/null
quiet() { local out; out="$("$@" 2>&1)" || { echo "${out}" >&2; exit 1; }; }   # print the output only when a step fails
quiet bash "${ROOT}/opsmate-platform/reset.sh"
quiet bash "${ROOT}/opsmate-platform/up.sh" default
echo "M14 cluster state: the M6 end state (default policy, three model servers, no client pod, no monitoring)"
