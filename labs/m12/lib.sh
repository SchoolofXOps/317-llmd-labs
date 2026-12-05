# Helpers for the M12 scripts. Sourced by the other scripts. Every kubectl call names the context.
CTX=kind-opsmate; NS=opsmate; NODE=opsmate-control-plane
k() { kubectl --context "${CTX}" -n "${NS}" "$@"; }
h() { helm --kube-context "${CTX}" -n "${NS}" "$@"; }
PIDFILE="$(mktemp)"
# Anything a script starts in the background is stopped when the script ends, even if it fails.
trap 'xargs kill <"${PIDFILE}" 2>/dev/null || true; rm -f "${PIDFILE}"' EXIT

ready_sims() { # running, not-terminating sim pods whose Ready condition is True
  k get pods -l app=sim -o json | jq '[.items[] | select(.metadata.deletionTimestamp == null) | select(any(.status.conditions[]?; .type == "Ready" and .status == "True"))] | length'
}
now() { # seconds since the epoch on the client pod's clock (the clock the probe uses), so events and requests share one clock
  k exec loadclient -- python -c 'import time; print("%.3f" % time.time())'
}
vm() { docker exec "${NODE}" cat /proc/loadavg 2>/dev/null | cut -d' ' -f1-3 || echo "-"; }
loadline() { echo "$1 host $(uptime | sed 's/.*load averages*: //')  vm $(vm)"; }
wait_settled() { # wait until three requests in a row succeed (after a restart the first ones can fail), at most 120 s
  local good=0 i
  for i in $(seq 1 120); do
    if k exec loadclient -- python -c 'import http.client,json,sys
c=http.client.HTTPConnection("inference-gateway.opsmate.svc.cluster.local",80,timeout=5)
c.request("POST","/v1/completions",json.dumps({"model":"opsmate-chat","prompt":"settle","max_tokens":2}),{"content-type":"application/json"})
sys.exit(0 if c.getresponse().status==200 else 1)' >/dev/null 2>&1; then good=$((good + 1)); else good=0; fi
    [ "${good}" -ge 3 ] && return 0; sleep 1
  done
  return 1
}
