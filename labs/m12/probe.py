#!/usr/bin/env python3
"""A steady stream of streaming requests that writes down what the client saw. Standard library only. Runs inside the loadclient pod.

Requests ARRIVE at RATE per second on a seeded random (Poisson) schedule, each asks for TOKENS tokens and is read as a stream.
One JSON line per request: when it was sent (epoch seconds on THIS pod's clock), the HTTP status, the pod that answered
(x-inference-pod), first-token time, total time, whether the stream ended with [DONE] ("done"), and the client-side error if any.
Status 200 with done=false is a stream that was cut off after it started. Times are SIMULATED seconds (the model is a simulator).
"""
import http.client, json, os, random, threading, time

HOST = os.environ.get("TARGET_HOST", "inference-gateway.opsmate.svc.cluster.local")
PORT = int(os.environ.get("TARGET_PORT", "80"))
SECONDS = float(os.environ.get("SECONDS_TOTAL", "60"))
RATE = float(os.environ.get("RATE", "3"))
TOKENS = int(os.environ.get("TOKENS", "150"))
TIMEOUT = float(os.environ.get("CLIENT_TIMEOUT", "20"))
SEED = int(os.environ.get("SEED", "42"))
PSEED = int(os.environ.get("PROMPT_SEED", str(SEED)))
MODEL = os.environ.get("MODEL", "opsmate-chat")
WORDS = "alpha bravo charlie delta echo foxtrot golf hotel india juliet kilo lima mike november".split()
lock = threading.Lock()


def one(prompt, sent):
    status, pod, first, ok, err, body = 0, "-", None, False, "", ""
    try:
        c = http.client.HTTPConnection(HOST, PORT, timeout=TIMEOUT)
        c.request("POST", "/v1/completions", json.dumps({"model": MODEL, "prompt": prompt, "max_tokens": TOKENS, "stream": True}),
                  {"content-type": "application/json"})
        r = c.getresponse()
        status, pod = r.status, r.getheader("x-inference-pod") or "-"
        if status == 200:
            while True:
                line = r.readline()
                if not line:
                    break
                if line.startswith(b"data:"):
                    if b"[DONE]" in line:
                        ok = True
                    elif first is None:
                        first = time.time()
        else:
            body = r.read()[:120].decode("utf8", "replace")
        c.close()
    except Exception as e:  # a lab client reports and carries on
        err = type(e).__name__
    done = time.time()
    row = {"t": round(sent, 3), "status": status, "pod": pod, "ttft": round(first - sent, 3) if first else None,
           "total": round(done - sent, 3), "done": ok, "err": err, "body": body}
    with lock:
        print(json.dumps(row), flush=True)


def settle():
    good, give_up = 0, time.time() + 120
    while good < 3 and time.time() < give_up:
        try:
            c = http.client.HTTPConnection(HOST, PORT, timeout=5)
            c.request("POST", "/v1/completions", json.dumps({"model": MODEL, "prompt": "settle", "max_tokens": 2}), {"content-type": "application/json"})
            r = c.getresponse()
            r.read()
            good = good + 1 if r.status == 200 else 0
            c.close()
        except Exception:  # noqa: BLE001
            good = 0
        if good < 3:
            time.sleep(1)


settle()
t0 = time.time()
print(json.dumps({"header": True, "start": round(t0, 3), "seconds": SECONDS, "rate": RATE, "tokens": TOKENS, "seed": SEED, "prompt_seed": PSEED,
                  "client_timeout": TIMEOUT}), flush=True)
rng, prng, ths, t = random.Random(SEED), random.Random(PSEED), [], 0.0
while True:
    t += rng.expovariate(RATE)
    if t >= SECONDS:
        break
    wait = t0 + t - time.time()
    if wait > 0:
        time.sleep(wait)
    th = threading.Thread(target=one, args=(" ".join(prng.choice(WORDS) for _ in range(20)), t0 + t))
    th.start()
    ths.append(th)
for th in ths:
    th.join()
print(json.dumps({"summary": True}), flush=True)
