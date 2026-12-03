# Helpers for the M10 scripts. Sourced by the other scripts. Every kubectl call names the context.
CTX=kind-opsmate; NS=opsmate
k() { kubectl --context "${CTX}" -n "${NS}" "$@"; }
PIDFILE="$(mktemp)"
# Anything a script starts in the background is stopped when the script ends, even if it fails.
trap 'xargs kill <"${PIDFILE}" 2>/dev/null || true; rm -f "${PIDFILE}"' EXIT

# Prometheus HTTP API through the Kubernetes API server's service proxy: no port-forward, nothing to clean up.
PROM_API="/api/v1/namespaces/monitoring/services/prometheus-server:80/proxy/api/v1"
papi() { kubectl --context "${CTX}" get --raw "${PROM_API}/$1"; }   # papi 'rules'
# One PromQL instant query. Prints the first value, or "-" if there is none.
prom() { # prom '<promql>'
  papi "query?query=$(printf %s "$1" | jq -sRr @uri)" 2>/dev/null | jq -r '.data.result[0].value[1] // "-"' 2>/dev/null || echo "-"
}

ready_sims() { # running, not-terminating sim pods whose Ready condition is True
  k get pods -l app=sim -o json | jq '[.items[] | select(.metadata.deletionTimestamp == null) | select(any(.status.conditions[]?; .type == "Ready" and .status == "True"))] | length'
}

wait_ready() { # wait_ready <n> [seconds]: until exactly n sim pods are Ready and no others are left (default wait 180 s)
  local n="$1" limit="${2:-180}" t=0
  while { [ "$(ready_sims)" -ne "${n}" ] || [ "$(k get pods -l app=sim --no-headers | wc -l | tr -d ' ')" -ne "${n}" ]; } && [ "${t}" -lt "${limit}" ]; do sleep 3; t=$((t + 3)); done
}
