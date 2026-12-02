#!/usr/bin/env bash
# Show what the APPROXIMATE prefix cache cannot see. (Needs: ./switch-policy.sh approx-prefix)
#   1. ask the router for prompt A    -> it picks some pod X and REMEMBERS "X has A"
#   2. flood X directly with other prompts -> X really evicts A (the router is never told)
#   3. ask the router for A again     -> it still picks X, but X has to recompute (cached_tokens=0)
# With precise-prefix the router would have heard the evictions and moved on.
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
GW=$(fwd svc/inference-gateway 80)
echo "--- 1. router, prompt A";  post "${GW}" A
X=$(post "${GW}" A | sed 's/pod=\([^ ]*\) .*/\1/'); echo "    second ask: pod=${X}"
echo "--- 2. flood ${X} directly"
XP=$(fwd "pod/${X}" 8000); for t in F1 F2 F3 F4 F5 F6 F7 F8; do post "${XP}" "${t}" >/dev/null; done
echo "--- 3. router, prompt A again (still ${X}? cached_tokens should be 0)"; post "${GW}" A
