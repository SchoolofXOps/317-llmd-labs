# Helpers for the M8 experiments (the port-forward helper is the fixed one from labs/m7/lib.sh: it starts kubectl itself,
# so the PID in the PID file is the real port-forward and the trap really stops it; it never reuses a busy local port).
CTX=kind-opsmate; NS=opsmate
k() { kubectl --context "${CTX}" -n "${NS}" "$@"; }
PIDFILE="$(mktemp)"
trap 'xargs kill <"${PIDFILE}" 2>/dev/null || true; rm -f "${PIDFILE}"' EXIT

fwd() { # fwd <kubectl-target> <remote-port>  -> prints a free local port that now forwards to the target
  local port
  while :; do
    port=$((20000 + $(od -An -N2 -tu2 /dev/urandom | tr -d ' ') % 20000))
    nc -z 127.0.0.1 "${port}" 2>/dev/null || break
  done
  kubectl --context "${CTX}" -n "${NS}" port-forward "$1" "${port}:$2" >/dev/null 2>&1 &
  echo $! >>"${PIDFILE}"
  for _ in $(seq 1 40); do nc -z 127.0.0.1 "${port}" 2>/dev/null && break; sleep 0.25; done
  echo "${port}"
}

role_pods() { # role_pods <prefill|decode>: names of the running, not-terminating pods with that role
  k get pods -l "llm-d.ai/role=$1" -o json | jq -r '.items[] | select(.metadata.deletionTimestamp == null and .status.phase == "Running") | .metadata.name'
}
pod_ip() { k get pod "$1" -o jsonpath='{.status.podIP}{"\n"}'; }

# A prompt of roughly <words> words that is NEW on every call (the tag and a random salt are part of the text), so no pod
# or router cache can hold it from an earlier request unless a script sends the same text twice on purpose.
make_prompt() { # make_prompt <tag> <words>
  local salt="${SALT:-$RANDOM$RANDOM}"
  echo "Context ${1}-${salt}. $(for i in $(seq 1 "$2"); do printf '%s-%04d ' "$1" "$i"; done)End of context."
}

# The router's decisions for one request id (needs the router flag v=4). Prints one JSON line:
#   decider = what the prefill decider saw; picks = which pod each scheduling profile chose, in order.
epp_trace() { # epp_trace <x-request-id>
  k logs deploy/opsmate-epp --since=10m | jq -R -s -c --arg id "$1" '
    [split("\n")[] | fromjson? | select(.["x-request-id"] == $id)] as $L
    | {decider: ([$L[] | select(.body == "Computed non-cached suffix") | {inputTokens, hitPrefixTokens, nonCachedTokens, threshold}] | first),
       picks: (reduce $L[] as $e ({p: null, out: []};
                 if $e.body == "Running scheduler profile" then .p = $e.profile
                 elif $e.body == "Completed running picker plugin successfully" then .out += [{profile: .p, pod: $e.result.TargetEndpoints[0].Endpoint.Name}]
                 else . end) | .out)}'
}

metric() { # metric <pod> <port> <metric-name-regex>  -> matching /metrics lines (through the API server proxy; no port-forward)
  k get --raw "/api/v1/namespaces/${NS}/pods/$1:$2/proxy/metrics" | grep -E "^$3" || true
}
