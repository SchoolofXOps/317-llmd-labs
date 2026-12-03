#!/usr/bin/env python3
"""A short burst from two tenants, from inside the loadclient pod. N requests per tenant, sent one every 25 ms (about 40 per second per tenant),
tiny answers. Prints how many of each status each tenant got, and the headers and body of one refused request."""
import collections, http.client, json, os, threading, time

N = int(os.environ.get("N", "40"))
TENANTS = os.environ.get("TENANTS", "team-a,team-b").split(",")
out, lock = [], threading.Lock()


def send(tenant):
    c = http.client.HTTPConnection("inference-gateway.opsmate.svc.cluster.local", 80, timeout=60)
    h = {"content-type": "application/json", "x-llm-d-inference-fairness-id": tenant, "x-llm-d-inference-objective": "background"}
    c.request("POST", "/v1/completions", json.dumps({"model": "opsmate-chat", "prompt": "hi", "max_tokens": 2}), h)
    r = c.getresponse()
    body = r.read().decode("utf8", "replace")
    with lock:
        out.append((tenant, r.status, {k.lower(): v for k, v in r.getheaders()}, body))


ts = []
for _ in range(N):
    for t in TENANTS:
        th = threading.Thread(target=send, args=(t,))
        th.start()
        ts.append(th)
    time.sleep(0.025)
for th in ts:
    th.join()
for (tenant, status), n in sorted(collections.Counter((o[0], o[1]) for o in out).items()):
    print("%-8s HTTP %s  x %d" % (tenant, status, n))
shed = [o for o in out if o[1] == 429]
if shed:
    t, s, hd, b = shed[0]
    print("one refused request (%s):" % t)
    for k in ("content-type", "x-ratelimit-limit", "x-ratelimit-remaining", "x-llm-d-request-dropped-reason"):
        if k in hd:
            print("  %-32s %s" % (k + ":", hd[k]))
    print("  body: " + b[:120])
