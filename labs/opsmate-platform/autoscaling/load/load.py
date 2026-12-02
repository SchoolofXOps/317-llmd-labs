#!/usr/bin/env python3
"""Seeded closed-loop load for the OpsMate lab. Standard library only.

WORKERS threads each send one request, wait for the answer, then send the next, for SECONDS seconds.
That keeps about WORKERS requests in flight at any moment. Every answer is printed as one line:
    <epoch-seconds> <status> <seconds-taken> <pod>
where <pod> comes from the X-Inference-Pod response header. A summary follows: requests per pod, and
the time each pod was first seen. The SEED fixes the prompt order, so two runs send the same traffic.
"""
import collections
import http.client
import json
import os
import random
import threading
import time

HOST = os.environ.get("TARGET_HOST", "inference-gateway.opsmate.svc.cluster.local")
PORT = int(os.environ.get("TARGET_PORT", "80"))
WORKERS = int(os.environ.get("WORKERS", "16"))
SECONDS = int(os.environ.get("SECONDS", "60"))
MAX_TOKENS = int(os.environ.get("MAX_TOKENS", "100"))
SEED = int(os.environ.get("SEED", "42"))

WORDS = "alpha bravo charlie delta echo foxtrot golf hotel india juliet kilo lima mike november".split()
lock = threading.Lock()
rows = []
t_end = time.time() + SECONDS


def worker(n):
    rng = random.Random(SEED * 1000 + n)
    while time.time() < t_end:
        prompt = " ".join(rng.choice(WORDS) for _ in range(20))
        body = json.dumps({"model": "opsmate-chat", "prompt": prompt, "max_tokens": MAX_TOKENS})
        start = time.time()
        pod, status = "-", 0
        try:
            c = http.client.HTTPConnection(HOST, PORT, timeout=60)
            c.request("POST", "/v1/completions", body, {"content-type": "application/json"})
            r = c.getresponse()
            r.read()
            status, pod = r.status, r.getheader("x-inference-pod") or "-"
            c.close()
        except Exception as e:  # noqa: BLE001 - a lab client reports and carries on
            status = f"ERR:{type(e).__name__}"
        done = time.time()
        with lock:
            rows.append((done, status, done - start, pod))
            print(f"{done:.1f} {status} {done - start:.2f} {pod}", flush=True)


threads = [threading.Thread(target=worker, args=(i,)) for i in range(WORKERS)]
t0 = time.time()
print(f"load-start {t0:.1f} workers={WORKERS} seconds={SECONDS} seed={SEED} max_tokens={MAX_TOKENS}", flush=True)
for t in threads:
    t.start()
for t in threads:
    t.join()

per_pod = collections.Counter(r[3] for r in rows)
first = {}
for done, _, _, pod in rows:
    first.setdefault(pod, done)
lat = sorted(r[2] for r in rows)
print(f"load-summary requests={len(rows)} errors={sum(1 for r in rows if r[1] != 200)} "
      f"p50={lat[len(lat) // 2]:.2f}s p95={lat[int(len(lat) * 0.95)]:.2f}s")
for pod, n in sorted(per_pod.items()):
    print(f"pod {pod} requests={n} first-served=+{first[pod] - t0:.0f}s")
