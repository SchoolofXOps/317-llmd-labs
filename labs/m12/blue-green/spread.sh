#!/usr/bin/env bash
# Send N small requests through the gateway and count them by status and by pool (the pod name tells blue "sim-..." from green "sim-green-...").
#   bash labs/m12/blue-green/spread.sh [N]
set -euo pipefail
kubectl --context kind-opsmate -n opsmate exec loadclient -- env N="${1:-100}" python -c '
import http.client, json, os, collections
c = collections.Counter()
for i in range(int(os.environ["N"])):
    h = http.client.HTTPConnection("inference-gateway.opsmate.svc.cluster.local", 80, timeout=20)
    h.request("POST", "/v1/completions", json.dumps({"model": "opsmate-chat", "prompt": "hello %d" % i, "max_tokens": 2}), {"content-type": "application/json"})
    r = h.getresponse(); r.read()
    pod = r.getheader("x-inference-pod") or "-"
    c[(r.status, "green" if pod.startswith("sim-green") else ("blue" if pod != "-" else "none"))] += 1
for (status, pool), n in sorted(c.items()):
    print("HTTP %s  pool %-5s %4d" % (status, pool, n))'
