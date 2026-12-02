#!/usr/bin/env python3
"""tradeoff.py - build ONE known pool state and ask the router about a prompt that only the BUSY pod has cached.
Runs in the loadclient pod. Standard library only. Prints one JSON document.

State: (1) the prompt P is sent straight to pod BUSY, so BUSY caches it and (precise mode) publishes events;
       (2) 7 workers keep 7 long requests open on BUSY (it runs 4 and queues 3);
       (3) 12 requests that share P's long prefix go through the gateway one at a time, each with its own x-request-id.
All latency figures are SIMULATED. Do not call this directly. Use  bash labs/m7/tradeoff.sh <prefix>.
"""
import argparse, http.client, json, random, threading, time

def req(host, port, body, headers=None, stream=False):
    c = http.client.HTTPConnection(host, port, timeout=120)
    h = {"content-type": "application/json", "connection": "close"}; h.update(headers or {})
    t = time.perf_counter(); c.request("POST", "/v1/completions", json.dumps(body), h)
    r = c.getresponse(); ttft = None; usage = {}; raw = b""
    while True:
        line = r.readline()
        if not line: break
        if stream:
            if line.startswith(b"data:") and b"[DONE]" not in line:
                if ttft is None: ttft = time.perf_counter() - t
                try:
                    d = json.loads(line[5:])
                    if d.get("usage"): usage = d["usage"]
                except Exception: pass
        else: raw += line
    if not stream:
        try: usage = json.loads(raw).get("usage", {})
        except Exception: pass
    c.close()
    return r.status, r.getheader("X-Inference-Pod"), ttft, usage

ap = argparse.ArgumentParser()
ap.add_argument("--busy-name", required=True); ap.add_argument("--busy-ip", required=True)
ap.add_argument("--prefix", required=True); ap.add_argument("--n", type=int, default=12)
ap.add_argument("--long", type=int, default=7); ap.add_argument("--words", type=int, default=150)
a = ap.parse_args()
salt = "%06d" % random.SystemRandom().randrange(10**6)
r = random.Random(salt)
vocab = "alert queue router cache prefix token block request pod node service cluster gateway policy latency budget incident review deploy rollout config".split()
P = f"Reference document {salt}. " + " ".join(r.choice(vocab) for _ in range(a.words)) + "."
st, pod, _, u = req(a.busy_ip, 8000, {"model": "opsmate-chat", "max_tokens": 2, "prompt": P + " Warm-up question."})
warm = {"status": st, "pod": pod, "prompt_tokens": u.get("prompt_tokens"), "cached_tokens": (u.get("prompt_tokens_details") or {}).get("cached_tokens")}
time.sleep(2.0)   # let the pod's events reach the router
done = threading.Event()
def hold(i):
    while not done.is_set():
        req(a.busy_ip, 8000, {"model": "opsmate-chat", "max_tokens": 120, "ignore_eos": True, "prompt": f"Direct load {i}: write a long answer."})
ths = [threading.Thread(target=hold, args=(i,)) for i in range(a.long)]
for t in ths: t.start()
time.sleep(1.0)
answers = []
for i in range(1, a.n + 1):
    st, pod, ttft, u = req("inference-gateway", 80, {"model": "opsmate-chat", "max_tokens": 4, "stream": True,
        "stream_options": {"include_usage": True}, "prompt": P + f" Question {i}: what is the next step?"},
        {"x-request-id": f"{a.prefix}-{i}"}, stream=True)
    answers.append({"id": f"{a.prefix}-{i}", "status": st, "pod": pod, "ttft": round(ttft, 3) if ttft else None,
                    "cached": (u.get("prompt_tokens_details") or {}).get("cached_tokens"), "prompt": u.get("prompt_tokens")})
done.set()
for t in ths: t.join()
ok = [x for x in answers if x["status"] == 200]
print(json.dumps({"busy_pod": a.busy_name, "warm": warm, "answers": answers,
                  "busy_pod_answers": sum(1 for x in ok if x["pod"] == a.busy_name),
                  "other_pods_answers": sum(1 for x in ok if x["pod"] != a.busy_name),
                  "cached_tokens_mean": round(sum(x["cached"] or 0 for x in ok) / len(ok)) if ok else 0,
                  "ttft_seconds_SIMULATED_median": sorted(x["ttft"] for x in ok if x["ttft"])[len([1 for x in ok if x["ttft"]]) // 2] if ok else None}))
