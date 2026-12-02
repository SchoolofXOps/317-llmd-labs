#!/usr/bin/env bash
# Deep Dive. Send one request to an in-cluster URL from a short-lived pod, so no port-forward is involved.
#   bash labs/m5/standalone/probe.sh http://sa-epp:8081        (Service name in namespace opsmate-standalone)
# Prints the HTTP status (or the connection error) and the X-Inference-Pod header.
URL="${1:?usage: probe.sh <base-url>}"
kubectl --context kind-opsmate -n opsmate-standalone run probe-$RANDOM --rm -i --quiet --restart=Never \
  --image=python:3.12-slim@sha256:5e2bdb1b0d542d5039cffb8181c65930093949194a65c365dfb1b0fe13a4fa5b -- \
  python -c '
import sys, json, urllib.request, urllib.error
req = urllib.request.Request(sys.argv[1] + "/v1/chat/completions",
  data=json.dumps({"model": "opsmate-chat", "max_tokens": 4, "messages": [{"role": "user", "content": "probe"}]}).encode(),
  headers={"content-type": "application/json"})
try:
    r = urllib.request.urlopen(req, timeout=10)
    print("HTTP", r.status, "| X-Inference-Pod:", r.headers.get("x-inference-pod"))
except urllib.error.HTTPError as e:
    print("HTTP", e.code, "| X-Inference-Pod:", e.headers.get("x-inference-pod"), "|", e.read().decode()[:110])
except Exception as e:
    print("no response:", type(e).__name__, e)
' "${URL}" 2>&1 | grep -v '^pod .* deleted'
