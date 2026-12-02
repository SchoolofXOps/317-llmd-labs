#!/usr/bin/env bash
# Put the DisaggregatedSet labels on the role pods by hand, the way the DisaggregatedSet controller would during a rollout.
#   bash labs/m8/deep-dive/revisions.sh two        first prefill + first decode = rev-a, second prefill + second decode = rev-b
#   bash labs/m8/deep-dive/revisions.sh lost-b     like "two", but the prefill pod of rev-b is gone: rev-b has a decode pod and no prefill pod
#   bash labs/m8/deep-dive/revisions.sh clear      remove the three labels again
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "$(dirname "${HERE}")/lib.sh"
P=($(role_pods prefill)); D=($(role_pods decode)); L=disaggregatedset.x-k8s.io
lab() { k label pod "$1" "${L}/name=opsmate" "${L}/role=$2" "${L}/revision=$3" --overwrite >/dev/null; }
case "${1:?usage: bash labs/m8/deep-dive/revisions.sh two|lost-b|clear}" in
  two)    lab "${P[0]}" prefill rev-a; lab "${D[0]}" decode rev-a; lab "${P[1]}" prefill rev-b; lab "${D[1]}" decode rev-b;;
  lost-b) lab "${P[0]}" prefill rev-a; lab "${D[0]}" decode rev-a; lab "${P[1]}" prefill rev-a; lab "${D[1]}" decode rev-b;;
  clear)  for p in "${P[@]}" "${D[@]}"; do k label pod "${p}" "${L}/name-" "${L}/role-" "${L}/revision-" >/dev/null; done;;
  *) echo "mode must be two, lost-b or clear" >&2; exit 2;;
esac
k get pods -l app=sim -L "${L}/revision" --no-headers | awk '{print $1, $NF}' | sed -E 's/-[a-z0-9]{5} / /'
