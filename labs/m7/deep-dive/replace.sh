#!/usr/bin/env bash
# What the router does when a model server pod is replaced. Needs the precise-prefix policy.
#   bash labs/m7/deep-dive/replace.sh
# 1. warm a new prompt on pod P directly and ask the router (expect score 10 on P)
# 2. delete P (the Deployment starts a replacement with a new name and IP)
# 3. ask the router for the same prompt again, then print the router's subscriber log lines
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/../lib.sh"
OUT="$(dirname "${BASH_SOURCE[0]}")/../results/replace.txt"; mkdir -p "$(dirname "${OUT}")"
main() {
RUN="$RANDOM$RANDOM"
GW=$(fwd svc/inference-gateway 80)
P=$(k get pods -l app=sim -o json | jq -r '[.items[] | select(.metadata.deletionTimestamp == null) | .metadata.name] | sort | .[0]')
echo "1. warm ${P} directly:  $(post "$(fwd "pod/${P}" 8000)" R)"; sleep 3
echo "   ask the router:      $(REQ_ID=dd-replace-1 post "$(fwd svc/inference-gateway 80)" R)"; sleep 1; echo "   scores: $(scores_for dd-replace-1)"
echo "2. delete ${P}"; k delete pod "${P}" --wait=true >/dev/null; k rollout status deploy/sim --timeout=120s >/dev/null; sleep 6
echo "   pods now: $(k get pods -l app=sim -o name | sed 's#pod/##' | sort | tr '\n' ' ')"
echo "3. ask the router again: $(REQ_ID=dd-replace-2 post "$(fwd svc/inference-gateway 80)" R)"; sleep 1; echo "   scores: $(scores_for dd-replace-2)"
echo "router log, subscriber lines from the last minutes:"
k logs deploy/opsmate-epp --since=10m | jq -R -r 'fromjson? | select(.body | test("subscriber"; "i")) | "\(.timestamp[11:19])  \(.body)  \(.endpoint // "")"' | tail -6
}
main | tee "${OUT}"
