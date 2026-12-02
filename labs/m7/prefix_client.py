#!/usr/bin/env python3
"""prefix_client.py - a seeded request mix with SHARED PROMPT PREFIXES. Runs inside the loadclient pod.
Standard library only. Prints one JSON document on stdout.

The mix: --families prompt families. A family is one long shared prefix (think: the assistant's policy
document, a repo summary, a runbook) followed by a short question that is different in every request.
Which family each request belongs to is fixed by --seed. The text of each prefix is made new for every run
(a random --salt) so earlier runs cannot leave a warm cache or a router memory behind.

Per request it records: which pod answered (X-Inference-Pod), the time to first token (streaming),
prompt_tokens and cached_tokens (the pod's own usage block). Next to the load it samples every pod's
vllm:num_requests_waiting. All latency figures are SIMULATED (the simulator's timing flags).

Do not call this directly. Use  bash labs/m7/run.sh <label> <url> [options].
"""
import argparse, http.client, json, os, random, re, threading, time
from collections import Counter, defaultdict
from urllib.parse import urlparse

WORDS = ("alert queue router cache prefix token block request pod node service cluster gateway policy "
         "latency budget incident review deploy rollout config secret volume ingress metric trace log "
         "owner ticket change window backup restore scale limit quota retry timeout health probe image "
         "registry release branch commit merge build test stage prod canary rollback error warning notice "
         "customer agent model prompt answer context summary section runbook step check status report "
         "capacity memory network storage region zone replica leader follower lease signal threshold").split()

def prefix_text(salt, fam, words):
    r = random.Random(f"{salt}-{fam}")
    return f"Reference document {salt}-{fam}. " + " ".join(r.choice(WORDS) for _ in range(words)) + "."

def pct(v, q):
    s = sorted(v)
    return round(s[min(len(s) - 1, int(q * len(s)))], 3) if s else None

def gauge(text, name):
    m = re.search(r"^" + re.escape(name) + r"(?:\{[^}]*\})?\s+([0-9.eE+-]+)$", text, re.M)
    return float(m.group(1)) if m else 0.0

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--url", required=True)
    ap.add_argument("--pods", required=True, help="name=ip,name=ip of every sim replica")
    ap.add_argument("--label", default="run")
    ap.add_argument("--model", default="opsmate-chat")
    ap.add_argument("--requests", type=int, default=150)
    ap.add_argument("--workers", type=int, default=6)
    ap.add_argument("--families", type=int, default=9)
    ap.add_argument("--prefix-words", type=int, default=150)
    ap.add_argument("--hot", type=float, default=0.0, help="share of requests that use family 0 (0 = all families equally likely)")
    ap.add_argument("--seed", type=int, default=7)
    ap.add_argument("--salt", default="")
    a = ap.parse_args()
    salt = a.salt or "%06d" % random.SystemRandom().randrange(10**6)
    u = urlparse(a.url); host, port = u.hostname, u.port or 80
    pods = dict(p.split("=", 1) for p in a.pods.split(","))
    rng = random.Random(a.seed)
    plan = []
    for i in range(a.requests):
        fam = 0 if (a.hot and rng.random() < a.hot) else rng.randrange(a.families)
        plan.append((i, fam))
    prefixes = {f: prefix_text(salt, f, a.prefix_words) for f in range(a.families)}
    jobs = list(reversed(plan)); lock = threading.Lock(); results = []; samples = []
    stop = threading.Event()

    def sampler():
        while not stop.is_set():
            row = {}
            for n, ip in pods.items():
                try:
                    c = http.client.HTTPConnection(ip, 8000, timeout=2); c.request("GET", "/metrics")
                    row[n] = int(gauge(c.getresponse().read().decode(), "vllm:num_requests_waiting")); c.close()
                except Exception:
                    row[n] = 0
            samples.append(row); time.sleep(0.2)

    def worker():
        while True:
            with lock:
                if not jobs: return
                i, fam = jobs.pop()
            body = json.dumps({"model": a.model, "max_tokens": 4, "stream": True,
                               "stream_options": {"include_usage": True},
                               "prompt": prefixes[fam] + f" Question {i}: what is the next step?"})
            t = time.perf_counter(); status, pod, ttft, usage = 0, "none", None, {}
            try:
                c = http.client.HTTPConnection(host, port, timeout=120)
                c.request("POST", "/v1/completions", body, {"content-type": "application/json", "connection": "close"})
                r = c.getresponse(); status, pod = r.status, r.getheader("X-Inference-Pod") or "no-header"
                while True:
                    line = r.readline()
                    if not line: break
                    if not line.startswith(b"data:") or b"[DONE]" in line: continue
                    if ttft is None: ttft = time.perf_counter() - t
                    try:
                        d = json.loads(line[5:])
                        if d.get("usage"): usage = d["usage"]
                    except Exception: pass
                c.close()
            except Exception as e:
                status, pod = 0, "error:" + type(e).__name__
            with lock:
                results.append({"i": i, "fam": fam, "status": status, "pod": pod, "ttft": ttft,
                                "prompt": usage.get("prompt_tokens", 0),
                                "cached": (usage.get("prompt_tokens_details") or {}).get("cached_tokens", 0) or 0})

    # Preflight: right after the router pod is replaced the gateway can answer HTTP 500 for a few seconds while it
    # reconnects to the new router. Wait for three good answers in a row, so that wait is not counted as load.
    good, tries, t_pre = 0, 0, time.perf_counter()
    while good < 3 and time.perf_counter() - t_pre < 90:
        tries += 1
        try:
            c = http.client.HTTPConnection(host, port, timeout=10)
            c.request("POST", "/v1/completions", json.dumps({"model": a.model, "max_tokens": 1, "prompt": "ping"}),
                      {"content-type": "application/json", "connection": "close"})
            r = c.getresponse(); r.read(); c.close()
            good = good + 1 if r.status == 200 else 0
        except Exception:
            good = 0
        if good < 3: time.sleep(0.5)
    preflight = {"tries": tries, "seconds": round(time.perf_counter() - t_pre, 1), "ready": good >= 3}
    st = threading.Thread(target=sampler); st.start()
    t0 = time.perf_counter()
    ws = [threading.Thread(target=worker) for _ in range(a.workers)]
    for w in ws: w.start()
    for w in ws: w.join()
    wall = time.perf_counter() - t0
    stop.set(); st.join()
    ok = [r for r in results if r["status"] == 200]
    prompt = sum(r["prompt"] for r in ok); cached = sum(r["cached"] for r in ok)
    fam_pods = defaultdict(set)
    for r in ok: fam_pods[r["fam"]].add(r["pod"])
    ttfts = [r["ttft"] for r in ok if r["ttft"] is not None]
    out = {"label": a.label, "url": a.url, "salt": salt, "seed": a.seed, "workers": a.workers, "requests": a.requests,
           "families": a.families, "hot": a.hot, "ok": len(ok), "errors": len(results) - len(ok),
           "failed_statuses": dict(Counter(f"{r['status']}" for r in results if r["status"] != 200)),
           "wall_seconds": round(wall, 2), "preflight": preflight,
           "per_pod_requests": dict(sorted(Counter(r["pod"] for r in ok).items())),
           "prompt_tokens": prompt, "cached_tokens": cached,
           "hit_ratio": round(cached / prompt, 3) if prompt else None,
           "cold_requests": sum(1 for r in ok if r["cached"] == 0),
           "mean_prompt_tokens": round(prompt / len(ok)) if ok else 0,
           "pods_per_family_mean": round(sum(len(s) for s in fam_pods.values()) / len(fam_pods), 2) if fam_pods else None,
           "max_waiting_any_pod": max((max(s.values()) for s in samples), default=0),
           "ttft_seconds_SIMULATED": {"p50": pct(ttfts, 0.5), "p95": pct(ttfts, 0.95)}}
    print(json.dumps(out, indent=2))

if __name__ == "__main__":
    main()
