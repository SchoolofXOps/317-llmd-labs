#!/usr/bin/env bash
# Make the green model servers a good release or a bad one. "bad" adds two flags: every request to a green pod is answered with HTTP 500
# at once (the process is alive and its health check passes, like a broken model file). "good" removes them again.
#   bash labs/m12/blue-green/green.sh bad|good
set -euo pipefail
K=(kubectl --context kind-opsmate -n opsmate)
case "${1:?bad|good}" in
  bad)  "${K[@]}" patch deploy sim-green --type=json -p '[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--failure-injection-rate=100"},{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--failure-types=server_error"}]' >/dev/null;;
  good) "${K[@]}" replace -f "$(dirname "${BASH_SOURCE[0]}")/sim-green.yaml" >/dev/null;;
  *) echo "bad or good" >&2; exit 2;;
esac
"${K[@]}" rollout status deploy/sim-green --timeout=120s
