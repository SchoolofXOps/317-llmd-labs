#!/usr/bin/env python3
"""One request through the gateway, from inside the loadclient pod. Prints what the CLIENT sees: status, the router's headers, the body.
Headers come from the environment: OBJECTIVE, FAIRNESS, TTL (all optional), MODEL (default opsmate-chat), TOKENS (default 8)."""
import http.client, json, os, time
h = {"content-type": "application/json"}
for env, name in (("OBJECTIVE", "x-llm-d-inference-objective"), ("FAIRNESS", "x-llm-d-inference-fairness-id"), ("TTL", "x-llm-d-inference-ttl")):
    if os.environ.get(env):
        h[name] = os.environ[env]
t = time.time()
c = http.client.HTTPConnection("inference-gateway.opsmate.svc.cluster.local", 80, timeout=60)
c.request("POST", "/v1/completions", json.dumps({"model": os.environ.get("MODEL", "opsmate-chat"), "prompt": "Say hello", "max_tokens": int(os.environ.get("TOKENS", "8"))}), h)
r = c.getresponse()
body = r.read().decode("utf8", "replace")
hd = {k.lower(): v for k, v in r.getheaders()}
print("HTTP %s  in %.2f s" % (r.status, time.time() - t))
for k in ("x-inference-pod", "x-llm-d-flow-queue-duration-ms", "x-llm-d-request-dropped-reason", "content-type", "x-ratelimit-limit"):
    if k in hd:
        print("%-34s %s" % (k + ":", hd[k]))
print("body: " + body[:200].replace("\n", " "))
