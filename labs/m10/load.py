#!/usr/bin/env python3
"""Seeded load generator for the M10 benchmark steps. Standard library only. Runs inside the loadclient pod.

It sends STREAMING completions, so it can measure what a user feels:
  ttft  = seconds from sending the request to the first streamed token
  itl   = mean seconds between streamed tokens after the first
  total = seconds from sending the request to the last token

MODE=closed   WORKERS threads each send, wait for the whole answer, then send again. Load follows the server: when the server slows
              down, the client sends less. (This is how a naive benchmark hides a stall: coordinated omission.)
MODE=open     Requests ARRIVE at RATE per second (seeded Poisson schedule) whether or not earlier ones have finished, like users do.
              Each request records when it was MEANT to start ("sched") and when it really started ("send"). If the client has
              MAXCONC requests open it must wait, and total_sched (counted from "sched") shows the delay that total (from "send") hides.

The first WARMUP seconds are sent and recorded with "warm": true. report.sh leaves them out. SEED fixes the arrival times and the prompts.
SEED fixes the arrival times; PROMPT_SEED (default: SEED) fixes the prompts. A router that remembers prompts (prefix-cache scoring) behaves differently when it sees
the same ones again, so a fair A/B gives every run its own PROMPT_SEED.
One JSON object per request goes to stdout; the first line is a header, the last line a one-line summary.
"""
import http.client, json, os, random, threading, time

HOST = os.environ.get("TARGET_HOST", "inference-gateway.opsmate.svc.cluster.local")
PORT = int(os.environ.get("TARGET_PORT", "80"))
MODE = os.environ.get("MODE", "open")
WORKERS = int(os.environ.get("WORKERS", "12"))
RATE = float(os.environ.get("RATE", "3"))
MAXCONC = int(os.environ.get("MAXCONC", "200"))
SECONDS = int(os.environ.get("SECONDS_TOTAL", "60"))
WARMUP = int(os.environ.get("WARMUP", "10"))
MAX_TOKENS = int(os.environ.get("MAX_TOKENS", "50"))
SEED = int(os.environ.get("SEED", "42"))
PROMPT_SEED = int(os.environ.get("PROMPT_SEED", str(SEED)))   # prompts can use their own seed; arrivals always use SEED
TRACE = os.environ.get("TRACEPARENT", "")  # optional W3C traceparent to send with every request (Deep Dive)
WORDS = "alpha bravo charlie delta echo foxtrot golf hotel india juliet kilo lima mike november".split()
lock = threading.Lock()
rows = []


def prompt_for(rng):
    return " ".join(rng.choice(WORDS) for _ in range(20))


def one(sched, prompt, t0, sem):
    """Send one streaming request and print what happened."""
    if sem is not None:
        sem.acquire()
    send = time.time()
    status, pod, first, last, chunks, gaps = 0, "-", None, None, 0, []
    try:
        c = http.client.HTTPConnection(HOST, PORT, timeout=180)
        headers = {"content-type": "application/json"}
        if TRACE:
            headers["traceparent"] = TRACE
        body = json.dumps({"model": "opsmate-chat", "prompt": prompt, "max_tokens": MAX_TOKENS, "stream": True})
        c.request("POST", "/v1/completions", body, headers)
        r = c.getresponse()
        status, pod = r.status, r.getheader("x-inference-pod") or "-"
        while True:
            line = r.readline() if status == 200 else b""
            if not line:
                break
            if line.startswith(b"data:") and b"[DONE]" not in line:
                now = time.time()
                if first is None:
                    first = now
                elif last is not None:
                    gaps.append(now - last)
                last = now
                chunks += 1
        if status != 200:
            r.read()
        c.close()
    except Exception as e:  # a lab client reports and carries on
        status = "ERR-" + type(e).__name__
    done = time.time()
    if sem is not None:
        sem.release()
    row = {"t": round(sched - t0, 3), "warm": (sched - t0) < WARMUP, "status": status, "pod": pod, "chunks": chunks,
           "wait": round(send - sched, 3),                                   # how late the client sent it
           "ttft": round(first - send, 3) if first else None,
           "itl": round(sum(gaps) / len(gaps), 4) if gaps else None,
           "total": round(done - send, 3),
           "total_sched": round(done - sched, 3)}
    with lock:
        rows.append(row)
        print(json.dumps(row), flush=True)


def settle():
    """After a router restart the first requests can fail. Wait for three good streamed answers in a row (at most 90 s). Not counted."""
    good, give_up = 0, time.time() + 90
    while good < 3 and time.time() < give_up:
        try:
            c = http.client.HTTPConnection(HOST, PORT, timeout=30)
            c.request("POST", "/v1/completions", json.dumps({"model": "opsmate-chat", "prompt": "settle", "max_tokens": 2}), {"content-type": "application/json"})
            r = c.getresponse()
            r.read()
            good = good + 1 if r.status == 200 else 0
            c.close()
        except Exception:  # noqa: BLE001
            good = 0
        if good < 3:
            time.sleep(1)


def closed(t0):
    def worker(n):
        rng = random.Random(PROMPT_SEED * 1000 + n)
        while time.time() < t0 + SECONDS:
            one(time.time(), prompt_for(rng), t0, None)
    ts = [threading.Thread(target=worker, args=(i,)) for i in range(WORKERS)]
    for t in ts:
        t.start()
    for t in ts:
        t.join()


def opened(t0):
    rng = random.Random(SEED)                    # arrival times
    prng = random.Random(PROMPT_SEED)            # prompts
    sem = threading.Semaphore(MAXCONC)
    ts, t = [], 0.0
    while True:
        t += rng.expovariate(RATE)           # seeded Poisson arrivals: the same schedule every run
        if t >= SECONDS:
            break
        wait = t0 + t - time.time()
        if wait > 0:
            time.sleep(wait)
        th = threading.Thread(target=one, args=(t0 + t, prompt_for(prng), t0, sem))
        th.start()
        ts.append(th)
    for th in ts:
        th.join()


settle()
t0 = time.time()
print(json.dumps({"header": True, "start": round(t0, 1), "mode": MODE, "rate": RATE if MODE == "open" else None, "workers": WORKERS if MODE == "closed" else None,
                  "maxconc": MAXCONC if MODE == "open" else None, "seconds": SECONDS, "warmup": WARMUP, "seed": SEED, "prompt_seed": PROMPT_SEED, "max_tokens": MAX_TOKENS}), flush=True)
(opened if MODE == "open" else closed)(t0)
ok = [r for r in rows if r["status"] == 200 and not r["warm"]]
bad = [r for r in rows if r["status"] != 200 and not r["warm"]]
print(json.dumps({"summary": True, "requests": len(ok) + len(bad), "errors": len(bad)}), flush=True)
