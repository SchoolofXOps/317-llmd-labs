#!/usr/bin/env python3
"""Seeded closed-loop load for the M9 lab. Standard library only. Runs inside the loadclient pod.

WORKERS threads each send one request, wait for the answer, then send the next, for SECONDS_TOTAL seconds, so about WORKERS
requests are in flight at any moment. Each answer is one line:  <epoch-seconds> <status> <seconds-taken> <pod>
(<pod> comes from the X-Inference-Pod response header). The SEED fixes the prompt order. A summary follows.
"""
import collections, http.client, json, os, random, threading, time

HOST = os.environ.get("TARGET_HOST", "inference-gateway.opsmate.svc.cluster.local")
PORT = int(os.environ.get("TARGET_PORT", "80"))
WORKERS = int(os.environ.get("WORKERS", "16"))
SECONDS = int(os.environ.get("SECONDS_TOTAL", "60"))
MAX_TOKENS = int(os.environ.get("MAX_TOKENS", "100"))
SEED = int(os.environ.get("SEED", "42"))
WORDS = "alpha bravo charlie delta echo foxtrot golf hotel india juliet kilo lima mike november".split()
lock = threading.Lock()
rows = []
t_end = 0


def worker(n):
    rng = random.Random(SEED * 1000 + n)
    while time.time() < t_end:
        prompt = " ".join(rng.choice(WORDS) for _ in range(20))
        body = json.dumps({"model": "opsmate-chat", "prompt": prompt, "max_tokens": MAX_TOKENS})
        start = time.time()
        pod, status = "-", 0
        try:
            c = http.client.HTTPConnection(HOST, PORT, timeout=120)
            c.request("POST", "/v1/completions", body, {"content-type": "application/json"})
            r = c.getresponse()
            r.read()
            status, pod = r.status, r.getheader("x-inference-pod") or "-"
            c.close()
        except Exception as e:  # a lab client reports and carries on
            status = "ERR-" + type(e).__name__
        done = time.time()
        with lock:
            rows.append((done, status, done - start, pod))
            print(f"{done:.1f} {status} {done - start:.2f} {pod}", flush=True)


def warm_up():
    """After a router restart the first requests can fail. Wait for three good answers in a row (at most 90 s); they are not counted."""
    good, give_up = 0, time.time() + 90
    while good < 3 and time.time() < give_up:
        try:
            c = http.client.HTTPConnection(HOST, PORT, timeout=30)
            c.request("POST", "/v1/completions", json.dumps({"model": "opsmate-chat", "prompt": "warm up", "max_tokens": 2}), {"content-type": "application/json"})
            r = c.getresponse()
            r.read()
            good = good + 1 if r.status == 200 else 0
            c.close()
        except Exception:  # noqa: BLE001
            good = 0
        if good < 3:
            time.sleep(1)


warm_up()
t_end = time.time() + SECONDS
t0 = time.time()
print(f"load-start {t0:.1f} workers={WORKERS} seconds={SECONDS} seed={SEED} max_tokens={MAX_TOKENS}", flush=True)
threads = [threading.Thread(target=worker, args=(i,)) for i in range(WORKERS)]
for t in threads:
    t.start()
for t in threads:
    t.join()
lat = sorted(r[2] for r in rows)
bad = [r for r in rows if r[1] != 200]
print(f"load-summary requests={len(rows)} errors={len(bad)} p50={lat[len(lat)//2]:.2f}s p95={lat[int(len(lat)*0.95)]:.2f}s", flush=True)
