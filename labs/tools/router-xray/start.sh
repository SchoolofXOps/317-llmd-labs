#!/usr/bin/env bash
# Start router-xray, the read-only live view of your opsmate router.
#   bash labs/tools/router-xray/start.sh [--port 8765]
# Stop it with Ctrl-C. It needs python3 (3.9 or newer) and kubectl, and reads only the kube-context kind-opsmate.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if ! command -v python3 >/dev/null 2>&1 || ! python3 -c 'import sys; sys.exit(0 if sys.version_info >= (3, 9) else 1)' 2>/dev/null; then
  echo "router-xray needs python3 3.9 or newer. Install it (https://www.python.org/downloads/) and run this again." >&2
  echo "Nothing else in the labs needs Python; the rest of the course works without this tool." >&2
  exit 1
fi
if ! command -v kubectl >/dev/null 2>&1; then
  echo "router-xray needs kubectl on your PATH (the same one the labs use)." >&2
  exit 1
fi
if ! kubectl config get-contexts -o name 2>/dev/null | grep -qx 'kind-opsmate'; then
  echo "The kube-context 'kind-opsmate' does not exist on this machine." >&2
  echo "Create the lab cluster first (see the Environment page); router-xray never falls back to another context." >&2
  exit 1
fi

# exec: Ctrl-C goes straight to the server, which stops its own kubectl calls, so nothing is left running.
PYTHONDONTWRITEBYTECODE=1 exec python3 "${HERE}/server.py" "$@"
