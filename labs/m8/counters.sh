#!/usr/bin/env bash
# What each pod says it did, read from its own /metrics. Run from the repository root.
#   bash labs/m8/counters.sh           one line per pod
#   bash labs/m8/counters.sh --json    the same as one JSON object (used by the other scripts and the checks)
# prefill pods: how many requests they finished and why. "remote_decode" = a prefill whose KV cache another pod will fetch.
# decode pods:  the sidecar's counters (requests it saw, how many it split into prefill + decode) and the simulator's own.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
rows=()
for p in $(role_pods prefill); do
  rd=$(metric "${p}" 8000 'vllm:request_success_total.*remote_decode' | awk '{print $NF}' | head -1); st=$(metric "${p}" 8000 'vllm:request_success_total.*finished_reason="stop"' | awk '{print $NF}' | head -1)
  pt=$(metric "${p}" 8000 'vllm:prompt_tokens_total' | awk '{print $NF}' | head -1)
  rows+=("$(jq -nc --arg p "${p}" --argjson rd "${rd:-0}" --argjson st "${st:-0}" --argjson pt "${pt:-0}" '{role:"prefill", pod:$p, remote_decode:$rd, stop:$st, prompt_tokens:$pt}')")
done
for p in $(role_pods decode); do
  dr=$(metric "${p}" 9100 'llm_d_disagg_sidecar_disagg_requests_total\{disagg_type="prefill-decode"\}' | awk '{print $NF}' | head -1)
  rq=$(metric "${p}" 9100 'llm_d_disagg_sidecar_requests_total' | awk '{s+=$NF} END{print s+0}')
  st=$(metric "${p}" 8200 'vllm:request_success_total.*finished_reason="stop"' | awk '{print $NF}' | head -1)
  rows+=("$(jq -nc --arg p "${p}" --argjson dr "${dr:-0}" --argjson rq "${rq:-0}" --argjson st "${st:-0}" '{role:"decode", pod:$p, sidecar_requests:$rq, sidecar_split:$dr, stop:$st}')")
done
if [ "${1:-}" = "--json" ]; then
  printf '%s\n' "${rows[@]}" | jq -sc '{prefill: [.[]|select(.role=="prefill")], decode: [.[]|select(.role=="decode")],
    totals: {prefill_remote_decode: ([.[]|select(.role=="prefill")|.remote_decode]|add // 0), sidecar_requests: ([.[]|select(.role=="decode")|.sidecar_requests]|add // 0), sidecar_split: ([.[]|select(.role=="decode")|.sidecar_split]|add // 0), decode_stop: ([.[]|select(.role=="decode")|.stop]|add // 0)}}'
else
  printf '%s\n' "${rows[@]}" | jq -r '[.role, .pod, (if .role=="prefill" then "prefilled-for-others=\(.remote_decode) prompt_tokens=\(.prompt_tokens)" else "sidecar_requests=\(.sidecar_requests) split_into_prefill+decode=\(.sidecar_split) answered=\(.stop)" end)] | @tsv' | column -t -s $'\t'
fi
