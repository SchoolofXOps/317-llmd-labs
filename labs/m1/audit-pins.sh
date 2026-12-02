#!/usr/bin/env bash
# audit-pins.sh - compare the image digests RUNNING in the opsmate cluster with labs/opsmate-platform/PINS.md.
# READ-ONLY: it only runs `docker inspect` and `kubectl get`. Exit 1 if a running digest is not in PINS.md.
#
#   bash labs/m1/audit-pins.sh
#
# Every kubectl call names --context kind-opsmate. Works with bash 3.2 (macOS) and bash 4/5.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PINS="${PINS_FILE:-${HERE}/../opsmate-platform/PINS.md}"   # PINS_FILE=<path> audits against another copy
CTX=kind-opsmate
[ -f "${PINS}" ] || { echo "cannot find ${PINS}" >&2; exit 2; }

bad=0; seen=0
audit() { # audit <label> <image-reference-with-@sha256>
  local label=$1 ref=$2 digest
  digest="sha256:${ref##*@sha256:}"
  seen=$((seen+1))
  if grep -q "${digest}" "${PINS}"; then printf 'pinned       %-14s %s\n' "${label}" "${ref%%@*}@${digest:0:19}"
  else printf 'NOT IN PINS  %-14s %s\n' "${label}" "${ref}"; bad=$((bad+1)); fi
}

# 1. The kind node image (Kubernetes itself): the container was created from tag@digest.
node_img=$(docker inspect opsmate-control-plane --format '{{.Config.Image}}' 2>/dev/null || true)
case "${node_img}" in
  *@sha256:*) audit node "${node_img}";;
  "") echo "no container opsmate-control-plane (cluster not created yet)";;
  *) printf 'NOT IN PINS  %-14s %s (tag only, no digest)\n' node "${node_img}"; bad=$((bad+1)); seen=$((seen+1));;
esac

# 2. Every image the pods in the course namespaces are running: containerd reports the digest it resolved.
for ns in opsmate agentgateway-system; do
  for ref in $(kubectl --context "${CTX}" -n "${ns}" get pods \
      -o jsonpath='{range .items[*]}{range .status.containerStatuses[*]}{.imageID}{"\n"}{end}{end}' 2>/dev/null | sort -u); do
    case "${ref}" in *@sha256:*) audit "${ns}" "${ref}";; *) printf 'NOT IN PINS  %-14s %s (no digest reported)\n' "${ns}" "${ref}"; bad=$((bad+1)); seen=$((seen+1));; esac
  done
done

echo "----"
if [ "${seen}" -eq 0 ]; then echo "nothing to audit yet"; exit 0; fi
if [ "${bad}" -gt 0 ]; then echo "${bad} of ${seen} running images are NOT in PINS.md"; exit 1; fi
echo "all ${seen} running images match PINS.md"
