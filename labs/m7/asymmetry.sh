#!/usr/bin/env bash
# Prove that precise prefix-cache routing really follows the pods' KV-cache events.
# (Needs: the precise-prefix policy.) M7 copy of opsmate-platform/policies/asymmetry.sh that uses labs/m7/lib.sh.
#
# The trick: we change cache state by talking DIRECTLY to sim pods, so the router can only
# learn about it through the ZMQ event stream. Then we ask the router about the SAME prompt twice.
#   1. warm prefix A on pod P            (direct)       -> router should pick P
#   2. ask the router for A              -> expect P
#   3. warm prefix A on pod Q too        (direct)       -> P and Q both hold A
#   4. flood P with other prompts        (direct)       -> P evicts A, Q still holds it
#   5. ask the router for A again        -> expect Q  (same prompt, same policy, different pod!)
# Repeated prompts alone cannot prove this: they also "stick" under approximate or random luck.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

read -r P Q _ <<<"$(k get pods -l app=sim -o jsonpath='{range .items[?(@.status.phase=="Running")]}{.metadata.name}{" "}{end}')"
echo "P=${P}  Q=${Q}"
GW=$(fwd svc/inference-gateway 80)

echo "--- baseline";                       counters
echo "--- 1. warm A on P directly";        post "$(fwd pod/${P} 8000)" A; sleep 3; counters
echo "--- 2. router asked for A (expect P)"; post "${GW}" A; echo "    scores: $(scores)"
echo "--- 3. warm A on Q directly";        post "$(fwd pod/${Q} 8000)" A; sleep 3; counters
echo "--- 4. flood P with 8 other prompts"
PP=$(fwd pod/${P} 8000); for t in F1 F2 F3 F4 F5 F6 F7 F8; do post "${PP}" "${t}" >/dev/null; done; sleep 3; counters
echo "--- 5. router asked for A again (expect Q)"; post "${GW}" A; echo "    scores: $(scores)"
