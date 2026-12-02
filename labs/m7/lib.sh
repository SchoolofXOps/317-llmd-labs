# Helpers for the M7 experiments (a copy of opsmate-platform/policies/lib.sh with two fixes: fwd starts kubectl itself, so
# the PID it records is kubectl's and the trap really stops the port-forward (the original records a wrapper subshell),
# and fwd never reuses a local port that is already listening.)
CTX=kind-opsmate; NS=opsmate
k() { kubectl --context "${CTX}" -n "${NS}" "$@"; }
PIDFILE="$(mktemp)"   # port-forwards run inside $(...) subshells, so we record their PIDs in a file
trap 'xargs kill <"${PIDFILE}" 2>/dev/null || true; rm -f "${PIDFILE}"' EXIT

# Always use a FRESH local port per port-forward. Re-using a port can silently talk to the
# previous (dying) forward, so a "warm pod Q" request would really hit pod P.
fwd() { # fwd <kubectl-target> <remote-port>  -> prints the local port
  local port
  while :; do   # a port nobody listens on yet (RANDOM repeats inside $(...) on macOS bash 3.2, so ask /dev/urandom)
    port=$((20000 + $(od -An -N2 -tu2 /dev/urandom | tr -d ' ') % 20000))
    nc -z 127.0.0.1 "${port}" 2>/dev/null || break
  done
  kubectl --context "${CTX}" -n "${NS}" port-forward "$1" "${port}:$2" >/dev/null 2>&1 &
  echo $! >>"${PIDFILE}"
  for _ in $(seq 1 40); do nc -z 127.0.0.1 "${port}" 2>/dev/null && break; sleep 0.25; done
  echo "${port}"
}
# Every run uses NEW prompt text (RUN suffix). A pod that already caches a prompt publishes no
# events when it sees it again, and a router that restarted has forgotten the old events,
# so re-using last run's prompts would hide the cache from the router.
RUN="${RUN:-$RANDOM}"
prompt() { local t="${1}-${RUN}"; echo "Context ${t}. $(for i in $(seq 1 30); do printf "%s-%04d " "${t}" "$i"; done)End of context ${t}."; }
post() { # post <port> <tag>  -> prints "pod=... cached_tokens=..."
  local body resp
  body=$(jq -n --arg p "$(prompt "$2")" '{model:"opsmate-chat",prompt:$p,max_tokens:4}')
  resp=$(curl -s -i "http://127.0.0.1:$1/v1/completions" -H 'content-type: application/json' -H "x-request-id: ${REQ_ID:-m7-$RANDOM}" -d "${body}" | tr -d '\r')
  local st; st=$(echo "${resp}" | head -n 1 | awk '{print $2}'); [ "${st}" = 200 ] || echo -n "status=${st:-none} "
  echo "pod=$(echo "${resp}" | awk -F': ' 'tolower($1)=="x-inference-pod"{print $2}')" \
       "$(echo "${resp}" | tail -n 1 | jq -r '"prompt_tokens=\(.usage.prompt_tokens) cached_tokens=\(.usage.prompt_tokens_details.cached_tokens)"')"
}
counters() { # router's KV index counters (ground truth for "events were consumed")
  local mp; mp=$(fwd svc/opsmate-epp 9090)
  curl -s "http://127.0.0.1:${mp}/metrics" | grep -E '^llm_d_epp_kv_cache_index_(admissions|evictions|lookup_requests|lookup_hits)_total' | sed "s/^llm_d_epp_kv_cache_index_/    /" || true
}
scores() { # last scoring decision of the router: pod -> weighted score
  k logs deploy/opsmate-epp --tail=400 | jq -sc '[.[]|select(.body=="Candidate pods for picking")]|last|.["endpoints-weighted-score"]|map({(.Endpoint.Name):.Score})|add'
}

scores_for() { # scores_for <request-id>: the router's weighted score per pod for that request (needs the router flag v=4)
  k logs deploy/opsmate-epp --since=5m | jq -R -s -c --arg id "$1" '[split("\n")[] | fromjson? | select(.body=="Candidate pods for picking" and .["x-request-id"]==$id)] | last | .["endpoints-weighted-score"] | map({(.Endpoint.Name | sub("-rank-0$";"")): .Score}) | add // {}'
}
