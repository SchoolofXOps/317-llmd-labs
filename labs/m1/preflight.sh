#!/usr/bin/env bash
# preflight.sh - check this machine is ready for the OpsMate labs. READ-ONLY: it never creates,
# installs, pulls, deletes or reconfigures anything. It prints one PASS / WARN / FAIL line per
# check and exits 1 if any check is FAIL. WARN means "works, but read the note".
#
#   bash labs/m1/preflight.sh
#
# Works with the bash 3.2 that ships on macOS and with bash 4/5 on Linux and WSL2.
set -u

# ---- thresholds (from course.config.json lab.tools and lab.requirements) -------------------------
MIN_DOCKER=24.0; MIN_KIND=0.27; MIN_KUBECTL=1.33; MIN_HELM=3.16
MIN_CPU=4; REC_CPU=8
# Memory the CONTAINER RUNTIME can use (the VM on macOS/WSL2, the whole host on native Linux).
# Measured footprint of the full stack is 2.2 GiB; the course budget for an 8 GB laptop is 4.5 GiB.
MIN_RAM_GIB=5        # below this the 4.5 GiB budget does not fit: FAIL
OK_RAM_GIB=6         # 6 GiB and up: comfortable for M1 to M8 and M11 to M13
REC_RAM_GIB=10       # 10 GiB and up: room for the monitoring modules (M9, M10)
MIN_DISK_GB=20; REC_DISK_GB=40
HARD_PORTS="8080 18080"          # used by the M1 lab (port-forward targets)
SOFT_PORTS="8000 9090 3000"      # used by later modules (sim, router metrics, Grafana)

NPASS=0; NWARN=0; NFAIL=0
row() { # row <PASS|WARN|FAIL> <check> <detail>
  printf '%-6s %-36s %s\n' "$1" "$2" "$3"
  case "$1" in PASS) NPASS=$((NPASS+1));; WARN) NWARN=$((NWARN+1));; FAIL) NFAIL=$((NFAIL+1));; esac
}
have() { command -v "$1" >/dev/null 2>&1; }

# version_ge <found> <wanted>  -> true when found >= wanted (compares major.minor only)
version_ge() {
  local fa fb wa wb
  fa=${1%%.*}; fb=${1#*.}; fb=${fb%%.*}; wa=${2%%.*}; wb=${2#*.}; wb=${wb%%.*}
  fa=${fa//[!0-9]/}; fb=${fb//[!0-9]/}; : "${fa:=0}" "${fb:=0}"
  [ "$fa" -gt "$wa" ] || { [ "$fa" -eq "$wa" ] && [ "$fb" -ge "$wb" ]; }
}
# first x.y(.z) found in a string
first_version() { echo "$1" | sed -E -n 's/^[^0-9]*([0-9]+\.[0-9]+(\.[0-9]+)?).*$/\1/p' | head -n 1; }

check_tool() { # check_tool <name> <version-string-or-empty> <min-or-empty> <install-hint>
  local name=$1 raw=$2 min=$3 hint=$4 v
  if [ -z "$raw" ]; then row FAIL "$name" "not found. $hint"; return; fi
  v=$(first_version "$raw")
  if [ -z "$min" ]; then row PASS "$name" "${v:-found}"; return; fi
  if [ -n "$v" ] && version_ge "$v" "$min"; then row PASS "$name" "$v (need >= $min)"
  else row FAIL "$name" "${v:-unreadable} is older than $min. $hint"; fi
}

echo "OpsMate preflight (read-only)"
echo "-----------------------------------------------------------------------------"
printf '%-6s %-36s %s\n' RESULT CHECK DETAIL
echo "-----------------------------------------------------------------------------"

# ---- 1. tools ------------------------------------------------------------------------------------
DOCKER_OK=0
if have docker; then
  dv=$(docker version --format '{{.Server.Version}}' 2>/dev/null || true)
  if [ -z "$dv" ]; then
    row FAIL "docker daemon" "the docker CLI is installed but the daemon does not answer. Start Rancher Desktop or Docker, wait until it is ready, retry"
  else
    DOCKER_OK=1; check_tool "docker (server)" "$dv" "$MIN_DOCKER" "Upgrade Docker Engine or Rancher Desktop"
  fi
else
  row FAIL "docker" "not found. Install Rancher Desktop (dockerd/moby engine) or Docker Engine"
fi
have kind    && check_tool kind    "$(kind version 2>/dev/null)" "$MIN_KIND" "Install kind: https://kind.sigs.k8s.io/" || row FAIL kind "not found. Install kind"
have kubectl && check_tool kubectl "$(kubectl version --client 2>/dev/null | head -n 1)" "$MIN_KUBECTL" "Upgrade kubectl" || row FAIL kubectl "not found. Install kubectl"
have helm    && check_tool helm    "$(helm version --short 2>/dev/null)" "$MIN_HELM" "Upgrade helm" || row FAIL helm "not found. Install helm"
if have helm; then
  hv=$(first_version "$(helm version --short 2>/dev/null)")
  case "$hv" in
    [4-9].*|[1-9][0-9].*) row WARN "helm major version" "Helm $hv found. The course was validated on Helm 3.22. Helm 4 has not been tested here; if a helm step fails, install Helm 3 (see Setup > Environment)";;
  esac
fi
have curl    && check_tool curl    "$(curl --version 2>/dev/null | head -n 1)" "" "" || row FAIL curl "not found. Install curl"
have jq      && check_tool jq      "$(jq --version 2>/dev/null)" "" "" || row FAIL jq "not found. Install jq"
have git     && check_tool git     "$(git --version 2>/dev/null)" "" "" || row FAIL git "not found. Install git"
have nc      && row PASS nc "found (the helper scripts use it to wait for port-forwards)" || row FAIL nc "not found. Install netcat (Ubuntu: sudo apt-get install -y netcat-openbsd)"
if have node; then
  nv=$(node --version 2>/dev/null); nm=${nv#v}; nm=${nm%%.*}
  if [ "${nm:-0}" -ge 18 ] 2>/dev/null; then row PASS "node (for labs/verify)" "$nv"; else row WARN "node (for labs/verify)" "$nv is older than 18. Only labs/verify needs it"; fi
else
  row WARN "node (for labs/verify)" "not found. Only the labs/verify checker needs it; the labs run without it"
fi

# ---- 2. container runtime resources --------------------------------------------------------------
if [ "$DOCKER_OK" -eq 1 ]; then
  info=$(docker info --format '{{.NCPU}} {{.MemTotal}} {{.OperatingSystem}}' 2>/dev/null || true)
  ncpu=$(echo "$info" | awk '{print $1}'); memb=$(echo "$info" | awk '{print $2}')
  os=$(echo "$info" | cut -d' ' -f3-)
  if [ -n "$ncpu" ] && [ "$ncpu" -ge "$MIN_CPU" ] 2>/dev/null; then
    if [ "$ncpu" -ge "$REC_CPU" ]; then row PASS "runtime CPUs" "$ncpu (recommended $REC_CPU or more)"
    else row PASS "runtime CPUs" "$ncpu (minimum $MIN_CPU met; $REC_CPU recommended)"; fi
  else row FAIL "runtime CPUs" "${ncpu:-?} CPUs visible to the container runtime, need >= $MIN_CPU. Raise it in Rancher Desktop > Preferences > Virtual Machine"; fi
  if [ -n "$memb" ] && [ "$memb" -gt 0 ] 2>/dev/null; then
    gib_x10=$(( memb * 10 / 1073741824 )); gib="$((gib_x10/10)).$((gib_x10%10))"
    gib_i=$(( memb / 1073741824 ))
    if [ "$gib_i" -ge "$REC_RAM_GIB" ]; then row PASS "runtime memory" "$gib GiB: room for every module, including the monitoring labs (M9, M10)"
    elif [ "$gib_i" -ge "$OK_RAM_GIB" ]; then row PASS "runtime memory" "$gib GiB: enough for M1 to M8 and M11 to M13; M9 and M10 may need the reduced path"
    elif [ "$gib_i" -ge "$MIN_RAM_GIB" ]; then row WARN "runtime memory" "$gib GiB: works for M1, but tight for later labs. Give the runtime 6 GiB or more"
    else row FAIL "runtime memory" "$gib GiB visible to the container runtime, need >= $MIN_RAM_GIB GiB (full stack: about 2.2 GiB, plus Kubernetes and page cache). Raise the VM memory"; fi
  else row FAIL "runtime memory" "could not read it from docker info"; fi
  row PASS "runtime OS" "${os:-unknown}"
fi

# ---- 3. free disk (host path where you cloned the repo) ------------------------------------------
free_kb=$(df -Pk . 2>/dev/null | awk 'NR==2{print $4}')
if [ -n "$free_kb" ]; then
  free_gb=$(( free_kb / 1048576 ))
  if [ "$free_gb" -ge "$REC_DISK_GB" ]; then row PASS "free disk" "${free_gb} GB free here (recommended $REC_DISK_GB)"
  elif [ "$free_gb" -ge "$MIN_DISK_GB" ]; then row WARN "free disk" "${free_gb} GB free here: minimum $MIN_DISK_GB met, $REC_DISK_GB recommended. The kind node image is 1.3 GB and the lab images add about 140 MB"
  else row FAIL "free disk" "${free_gb} GB free here, need >= $MIN_DISK_GB GB. Free some space or prune: docker system prune"; fi
else row WARN "free disk" "could not read df output"; fi

# ---- 4. localhost ports --------------------------------------------------------------------------
port_busy() { nc -z 127.0.0.1 "$1" >/dev/null 2>&1; }
if have nc; then
  busy=""; for p in $HARD_PORTS; do port_busy "$p" && busy="$busy $p"; done
  if [ -z "$busy" ]; then row PASS "ports $HARD_PORTS" "free (the M1 lab port-forwards here)"
  else row FAIL "ports $HARD_PORTS" "in use:$busy. Find the process: lsof -nP -iTCP:<port> -sTCP:LISTEN. Stop it, or pick another port (see the lab's recovery guide)"; fi
  busy=""; for p in $SOFT_PORTS; do port_busy "$p" && busy="$busy $p"; done
  if [ -z "$busy" ]; then row PASS "ports $SOFT_PORTS" "free (used by later modules)"
  else row WARN "ports $SOFT_PORTS" "in use:$busy. Fine for M1; later labs may need a different local port"; fi
fi

# ---- 5. existing clusters ------------------------------------------------------------------------
if have kind && [ "$DOCKER_OK" -eq 1 ]; then
  clusters=$(kind get clusters 2>/dev/null || true)
  if echo "$clusters" | grep -qx opsmate; then
    row WARN "kind cluster 'opsmate'" "already exists. The lab will reuse it. For a clean start run: bash labs/opsmate-platform/cluster/destroy.sh"
  else row PASS "kind cluster 'opsmate'" "does not exist yet (the lab creates it)"; fi
  others=$(echo "$clusters" | grep -v -x -e opsmate -e '' | tr '\n' ' ')
  if [ -n "$others" ]; then row PASS "other kind clusters" "$others(never touched: every course command uses --context kind-opsmate)"; fi
fi
if have kubectl; then
  cur=$(kubectl config current-context 2>/dev/null || true)
  row PASS "current kube-context" "${cur:-none} (unchanged by the labs)"
fi

# ---- 6. network (image registries and release downloads) -----------------------------------------
if have curl; then
  for url in https://ghcr.io/v2/ https://cr.agentgateway.dev/v2/ https://github.com/; do
    code=$(curl -s -o /dev/null -m 8 -w '%{http_code}' "$url" 2>/dev/null || true)
    case "$code" in
      200|301|302|401|404) row PASS "network ${url#https://}" "reachable (HTTP $code)";;
      *) row WARN "network ${url#https://}" "no answer (HTTP ${code:-none}). The first bring-up pulls images and CRDs from here; check proxy or VPN";;
    esac
  done
fi

echo "-----------------------------------------------------------------------------"
echo "PASS $NPASS   WARN $NWARN   FAIL $NFAIL"
if [ "$NFAIL" -gt 0 ]; then
  echo "RESULT: FAIL. Fix the FAIL lines above (see site page Setup > Environment), then run this again."
  exit 1
fi
echo "RESULT: PASS. Nothing was changed on your machine."
exit 0
