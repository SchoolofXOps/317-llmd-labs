#!/usr/bin/env bash
# Rebuild the end state of the M11 lab on top of the M6 end state: the M10 monitoring (Prometheus with the SLO rules, Grafana) and the load
# client, the two InferenceObjectives, and the router on policy "flow". Safe to repeat.   bash labs/m11/catch-up.sh
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; ROOT="$(dirname "${HERE}")"
k() { kubectl --context kind-opsmate -n opsmate "$@"; }
bash "${ROOT}/m10/catch-up.sh"
k apply -f "${HERE}/objectives.yaml"
bash "${HERE}/policy.sh" flow
# The first requests after a router restart can fail. Wait for three good answers in a row (the load tool does the same before every run).
good=0; for _ in $(seq 1 60); do
  if OBJECTIVE=interactive bash "${HERE}/ask.sh" 2>/dev/null | head -n 1 | grep -q '^HTTP 200'; then good=$((good + 1)); else good=0; fi
  [ "${good}" -ge 3 ] && break; sleep 2
done
echo "M11 state is ready: flow control on, objectives interactive and background, Prometheus and Grafana up"
