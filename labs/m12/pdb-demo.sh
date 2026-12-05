#!/usr/bin/env bash
# What a PodDisruptionBudget does and does not do. With the budget in place (maxUnavailable 1) one pod is frozen until it is NotReady,
# and then a second pod is evicted (the way `kubectl drain` does it): the API server refuses. After the frozen pod recovers, the same
# eviction is allowed.   bash labs/m12/pdb-demo.sh
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
P=($(k get pods -l app=sim -o jsonpath='{.items[*].metadata.name}'))
echo "freezing ${P[0]}"; bash "${HERE}/fault.sh" freeze "${P[0]}" >/dev/null
for _ in $(seq 1 40); do [ "$(k get pdb sim -o jsonpath='{.status.disruptionsAllowed}')" = 0 ] && break; sleep 2; done
k get pdb sim
echo "evicting ${P[1]} while ${P[0]} is NotReady:"; bash "${HERE}/evict.sh" "${P[1]}"
bash "${HERE}/fault.sh" thaw "${P[0]}" >/dev/null
for _ in $(seq 1 40); do [ "$(k get pdb sim -o jsonpath='{.status.disruptionsAllowed}')" = 1 ] && break; sleep 2; done
k get pdb sim
echo "evicting ${P[1]} when all three are Ready:"; bash "${HERE}/evict.sh" "${P[1]}"
