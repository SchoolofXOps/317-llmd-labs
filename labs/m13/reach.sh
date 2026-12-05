#!/usr/bin/env bash
# Try one connection from a pod and print what happened.   reach.sh <from-pod> <sim|gateway>
# Prints a header row and one result row. A timeout means something dropped the packets; a refusal or an HTTP error means the server answered.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
FROM="${1:?from pod}"; TO="${2:?sim|gateway}"
case "${TO}" in
  sim)     URL="http://sim.opsmate.svc.cluster.local:8000/v1/models";;
  gateway) URL="http://inference-gateway.opsmate.svc.cluster.local/v1/models";;
  *) echo "usage: reach.sh <from-pod> sim|gateway" >&2; exit 2;;
esac
printf '%-12s %-9s %-34s %s\n' FROM TO RESULT SECONDS
k exec "${FROM}" -- python -c '
import sys, time, urllib.request, urllib.error
url, frm, to = sys.argv[1:4]; t = time.time()
try:
    r = urllib.request.urlopen(url, timeout=5); res = "HTTP %d" % r.status
except urllib.error.HTTPError as e: res = "HTTP %d" % e.code
except Exception as e:
    reason = getattr(e, "reason", e)
    res = "refused" if "refused" in str(reason).lower() else ("TIMEOUT (dropped)" if "timed out" in str(reason) else str(reason)[:30])
print("%-12s %-9s %-34s %.1f" % (frm, to, res, time.time() - t))' "${URL}" "${FROM}" "${TO}"
