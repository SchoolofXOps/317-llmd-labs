# Helpers for the M9 experiments. Sourced by the other scripts. Every kubectl call names the context.
CTX=kind-opsmate; NS=opsmate
k() { kubectl --context "${CTX}" -n "${NS}" "$@"; }
PIDFILE="$(mktemp)"
trap 'xargs kill <"${PIDFILE}" 2>/dev/null || true; rm -f "${PIDFILE}"' EXIT

# Run a PromQL instant query inside the Prometheus pod (no port-forward) and print the first value, or "-" if there is none.
prom() { # prom '<promql>'
  kubectl --context "${CTX}" -n monitoring exec deploy/prometheus-server -c prometheus-server -- \
    wget -qO- "http://localhost:9090/api/v1/query?query=$(printf %s "$1" | jq -sRr @uri)" 2>/dev/null \
    | jq -r '.data.result[0].value[1] // "-"' 2>/dev/null || echo "-"
}

ready_sims() { # running, not-terminating sim pods whose Ready condition is True
  k get pods -l app=sim -o json | jq '[.items[] | select(.metadata.deletionTimestamp == null) | select(any(.status.conditions[]?; .type == "Ready" and .status == "True"))] | length'
}

# Run the seeded load client inside the loadclient pod, in the background. Prints the PID of the kubectl exec.
start_load() { # start_load <label> <workers> <seconds>   (extra env for load.py: pass VAR=value before the call)
  local label="$1" workers="$2" seconds="$3" here
  here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
  mkdir -p "${here}/results"
  k exec -i loadclient -- env WORKERS="${workers}" SECONDS_TOTAL="${seconds}" SEED="${SEED:-42}" MAX_TOKENS="${MAX_TOKENS:-100}" \
    python -u - < "${here}/load.py" > "${here}/results/${label}.load.log" 2>&1 &
  LOADPID=$!; echo "${LOADPID}" >> "${PIDFILE}"
}

rnd() { # rnd <number-or-dash>: round to a whole number, keep "-" as it is
  case "$1" in ''|-) echo "-";; *) printf '%.0f' "$1";; esac
}

wait_ready() { # wait_ready <n> [seconds]: until n sim pods are Ready (default wait 180 s)
  local n="$1" limit="${2:-180}" t=0
  while [ "$(ready_sims)" -lt "${n}" ] && [ "${t}" -lt "${limit}" ]; do sleep 3; t=$((t + 3)); done
}
