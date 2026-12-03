#!/usr/bin/env python3
"""Seeded two-class load for the M11 steps. Standard library only. Runs inside the loadclient pod (nothing to install).

Two kinds of client share ONE endpoint, like the OpsMate platform:
  chat   Interactive assistant users. Requests ARRIVE at CHAT_RATE per second (seeded Poisson schedule), short answers (CHAT_TOKENS).
  agent  Background code-review agents. AGENTS="team-a:16,team-b:8" means tenant team-a runs 16 parallel callers and team-b runs 8.
         Each caller sends a long request, waits for the whole answer, then sends the next one, with no pause. A caller that is refused
         with HTTP 429 or 503 waits RETRY_WAIT seconds and sends the SAME request again (up to RETRIES times): the retry habit of agent code.

HDRS=1 labels the traffic: chat gets x-llm-d-inference-objective: interactive, agents get background and their tenant as
x-llm-d-inference-fairness-id. HDRS=0 sends no labels at all (the router treats everything alike).
SESSION=1 makes each agent caller send a `session-id` header (team-a-s03, ...) and no fairness ID. AGENT_TTL (for example 5s) adds x-llm-d-inference-ttl to agent requests: the longest THIS request may wait in the router queue.
All requests STREAM, so first-token time (ttft) is measured as a user feels it. The first WARMUP seconds are recorded with "warm": true.
One JSON object per attempt goes to stdout; the first line is a header, the last line a one-line summary.
"""
import http.client, json, os, random, threading, time

HOST = os.environ.get("TARGET_HOST", "inference-gateway.opsmate.svc.cluster.local")
PORT = int(os.environ.get("TARGET_PORT", "80"))
SECONDS = int(os.environ.get("SECONDS_TOTAL", "60"))
WARMUP = int(os.environ.get("WARMUP", "10"))
SEED = int(os.environ.get("SEED", "42"))
PROMPT_SEED = int(os.environ.get("PROMPT_SEED", str(SEED)))
CHAT_RATE = float(os.environ.get("CHAT_RATE", "2"))
CHAT_TOKENS = int(os.environ.get("CHAT_TOKENS", "40"))
AGENTS = [(a.split(":")[0], int(a.split(":")[1])) for a in os.environ.get("AGENTS", "team-a:16,team-b:8").split(",") if a]
AGENT_TOKENS = int(os.environ.get("AGENT_TOKENS", "150"))
AGENT_START = float(os.environ.get("AGENT_START", "0"))     # seconds after the start before the agents begin
RETRIES = int(os.environ.get("RETRIES", "3"))
RETRY_WAIT = float(os.environ.get("RETRY_WAIT", "1"))
AGENT_TTL = os.environ.get("AGENT_TTL", "")
HDRS = os.environ.get("HDRS", "1") == "1"
SESSION = os.environ.get("SESSION", "0") == "1"   # agents send a session-id header (one per caller) instead of a fairness ID
CHAT_FID = os.environ.get("CHAT_FID", "support-chat")
WORDS = "alpha bravo charlie delta echo foxtrot golf hotel india juliet kilo lima mike november".split()
lock = threading.Lock()


def prompt_for(rng, n):
    return " ".join(rng.choice(WORDS) for _ in range(n))


def attempt(cls, tenant, prompt, tokens, t0, sched, n, caller=0):
    """One streaming request. Prints one row. Returns the HTTP status."""
    h = {"content-type": "application/json"}
    if HDRS:
        h["x-llm-d-inference-objective"] = "interactive" if cls == "chat" else "background"
        if SESSION and cls == "agent":
            h["session-id"] = "%s-s%02d" % (tenant, caller)   # the router can derive the flow from this (agent-identity plugin)
        else:
            h["x-llm-d-inference-fairness-id"] = tenant
        if cls == "agent" and AGENT_TTL:
            h["x-llm-d-inference-ttl"] = AGENT_TTL
    send = time.time()
    status, pod, first, last, gaps, qms, reason, msg = 0, "-", None, None, [], None, None, ""
    try:
        c = http.client.HTTPConnection(HOST, PORT, timeout=180)
        c.request("POST", "/v1/completions", json.dumps({"model": "opsmate-chat", "prompt": prompt, "max_tokens": tokens, "stream": True}), h)
        r = c.getresponse()
        status, pod = r.status, r.getheader("x-inference-pod") or "-"
        qms, reason = r.getheader("x-llm-d-flow-queue-duration-ms"), r.getheader("x-llm-d-request-dropped-reason")
        if status == 200:
            while True:
                line = r.readline()
                if not line:
                    break
                if line.startswith(b"data:") and b"[DONE]" not in line:
                    now = time.time()
                    if first is None:
                        first = now
                    elif last is not None:
                        gaps.append(now - last)
                    last = now
        else:
            msg = r.read()[:160].decode("utf8", "replace")
        c.close()
    except Exception as e:  # a lab client reports and carries on
        status = "ERR-" + type(e).__name__
    done = time.time()
    row = {"cls": cls, "tenant": tenant, "t": round(sched - t0, 3), "warm": (sched - t0) < WARMUP, "status": status, "attempt": n, "pod": pod,
           "ttft": round(first - send, 3) if first else None, "total": round(done - send, 3), "queue_ms": int(qms) if qms else None,
           "reason": reason, "msg": msg}
    with lock:
        print(json.dumps(row), flush=True)
    return status


def settle():
    """After a router restart the first requests can fail. Wait for three good answers in a row (at most 90 s). Not counted."""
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


def chat(t0):
    rng, prng, ts, t = random.Random(SEED), random.Random(PROMPT_SEED), [], 0.0
    while CHAT_RATE > 0:
        t += rng.expovariate(CHAT_RATE)                 # seeded arrivals: the same schedule every run
        if t >= SECONDS:
            break
        wait = t0 + t - time.time()
        if wait > 0:
            time.sleep(wait)
        th = threading.Thread(target=attempt, args=("chat", CHAT_FID, prompt_for(prng, 20), CHAT_TOKENS, t0, t0 + t, 1))
        th.start()
        ts.append(th)
    for th in ts:
        th.join()


def agent(t0, tenant, k):
    rng = random.Random(PROMPT_SEED * 1000 + k)
    time.sleep(max(0, t0 + AGENT_START - time.time()))
    while time.time() < t0 + SECONDS:
        prompt = prompt_for(rng, 30)
        for n in range(1, RETRIES + 2):
            st = attempt("agent", tenant, prompt, AGENT_TOKENS, t0, time.time(), n, k)
            if st not in (429, 503) or time.time() >= t0 + SECONDS:
                break
            time.sleep(RETRY_WAIT)


settle()
t0 = time.time()
print(json.dumps({"header": True, "start": round(t0, 1), "seconds": SECONDS, "warmup": WARMUP, "seed": SEED, "prompt_seed": PROMPT_SEED, "chat_rate": CHAT_RATE,
                  "agents": AGENTS, "hdrs": HDRS, "agent_ttl": AGENT_TTL, "retries": RETRIES}), flush=True)
threads = [threading.Thread(target=chat, args=(t0,))]
k = 0
for tenant, n in AGENTS:
    for _ in range(n):
        threads.append(threading.Thread(target=agent, args=(t0, tenant, k)))
        k += 1
for th in threads:
    th.start()
for th in threads:
    th.join()
print(json.dumps({"summary": True}), flush=True)
