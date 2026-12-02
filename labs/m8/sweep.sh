#!/usr/bin/env bash
# How long must a prompt be before the router splits it? Sends N new prompts of each size (in words) through the gateway, one at a time,
# and counts how many the decode sidecars split into prefill + decode. Run from the repository root.
#   bash labs/m8/sweep.sh [N] [words ...]        default: N=8 and sizes 6 12 18 24 30 60 120
# The router decides from ITS OWN estimate of the prompt's tokens (see "inputTokens" in trace.sh), not from the pod's count.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
N="${1:-8}"; shift || true; SIZES=("$@"); [ ${#SIZES[@]} -gt 0 ] || SIZES=(6 12 18 24 30 60 120)
GW=$(fwd svc/inference-gateway 80)
split() { bash "${HERE}/counters.sh" --json | jq '.totals.sidecar_split'; }
main() {
printf '%-8s %-14s %-12s %-10s\n' words prompt_tokens split_of_N prompt_tokens_estimated_by_router
for w in "${SIZES[@]}"; do
  s0=$(split); ptok=0; ID="sweep-${w}-${RANDOM}"
  for i in $(seq 1 "${N}"); do
    body=$(jq -n --arg p "$(make_prompt "sw${w}x${i}" "${w}")" '{model:"opsmate-chat",prompt:$p,max_tokens:2}')
    ptok=$(curl -s -m 60 "http://127.0.0.1:${GW}/v1/completions" -H 'content-type: application/json' -H "x-request-id: ${ID}-${i}" -d "${body}" | jq -r '.usage.prompt_tokens')
  done
  s1=$(split); sleep 1
  est=$(epp_trace "${ID}-1" | jq -r '.decider.inputTokens // "(no decision logged)"')
  printf '%-8s %-14s %-12s %-10s\n' "${w}" "${ptok}" "$((s1 - s0)) of ${N}" "${est}"
done
}
mkdir -p "${HERE}/results"; main >"${HERE}/results/sweep.txt" 2>&1; cat "${HERE}/results/sweep.txt"
