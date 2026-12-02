#!/usr/bin/env python3
"""spread.py - measure how a fixed, seeded workload spreads over the sim replicas.

Runs INSIDE the cluster (in the `loadclient` pod), so it goes through Service load balancing
instead of around it. Standard library only. Prints one JSON document on stdout.

What it records, per pod:
  requests           how many responses carried that pod's X-Inference-Pod header
  long_requests      how many of those were the long kind (--long-tokens)
  generation_tokens  the pod's own vllm:generation_tokens_total, after minus before
  prompt_tokens      the pod's own vllm:prompt_tokens_total, after minus before
The first number is what a connection-level balancer can count. The second is the work.

Do not call this directly. Use  bash labs/m3/spread.sh <label> [options]  - it resolves the pod IPs,
runs this script in the loadclient pod and saves the JSON under labs/m3/results/.
All latency figures are SIMULATED (they come from the simulator's latency flags).
"""
import argparse, http.client, json, random, re, threading, time
from collections import Counter
from urllib.parse import urlparse

def scrape(ip, port=8000):
    c = http.client.HTTPConnection(ip, port, timeout=5)
    c.request("GET", "/metrics")
    text = c.getresponse().read().decode()
    c.close()
    def total(name):
        return sum(float(v) for v in re.findall(r"^" + re.escape(name) + r"(?:\{[^}]*\})?\s+([0-9.eE+-]+)$", text, re.M))
    return {"generation_tokens": total("vllm:generation_tokens_total"),
            "prompt_tokens": total("vllm:prompt_tokens_total"),
            "request_success": total("vllm:request_success_total")}

def percentile(values, q):
    s = sorted(values)
    return round(s[min(len(s) - 1, int(q * len(s)))], 3) if s else None

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--url", default="http://sim:8000", help="where to send requests (a Service name inside the cluster)")
    ap.add_argument("--pods", required=True, help="name=ip,name=ip of every replica, for the metric scrape")
    ap.add_argument("--label", default="run")
    ap.add_argument("--model", default="opsmate-chat")
    ap.add_argument("--requests", type=int, default=60)
    ap.add_argument("--workers", type=int, default=6, help="concurrent client threads")
    ap.add_argument("--conn", choices=["new", "keepalive"], default="new",
                    help="new = a fresh TCP connection per request; keepalive = each worker reuses one connection")
    ap.add_argument("--long-fraction", type=float, default=0.2, help="share of requests that ask for many output tokens")
    ap.add_argument("--short-tokens", type=int, default=8)
    ap.add_argument("--long-tokens", type=int, default=120)
    ap.add_argument("--seed", type=int, default=7, help="fixes WHICH requests are long; where each lands is up to the network")
    a = ap.parse_args()

    u = urlparse(a.url)
    host, port = u.hostname, u.port or 80
    pods = dict(p.split("=", 1) for p in a.pods.split(","))

    rng = random.Random(a.seed)
    plan = [(i, a.long_tokens if rng.random() < a.long_fraction else a.short_tokens) for i in range(a.requests)]
    jobs = list(reversed(plan))
    lock = threading.Lock()
    results = []

    before = {n: scrape(ip) for n, ip in pods.items()}

    def worker():
        conn = None
        while True:
            with lock:
                if not jobs:
                    break
                i, max_tokens = jobs.pop()
            body = json.dumps({"model": a.model, "max_tokens": max_tokens,
                               "messages": [{"role": "user", "content": f"Summarise incident ticket number {i}."}]})
            headers = {"content-type": "application/json"}
            if a.conn == "new":
                headers["connection"] = "close"
                conn = http.client.HTTPConnection(host, port, timeout=60)
            elif conn is None:
                conn = http.client.HTTPConnection(host, port, timeout=60)
            t0 = time.perf_counter()
            status, pod = 0, "none"
            try:
                conn.request("POST", "/v1/chat/completions", body, headers)
                r = conn.getresponse()
                r.read()
                status, pod = r.status, r.getheader("X-Inference-Pod") or "no-header"
            except Exception as e:  # keep going: a failed request is data
                status, pod = 0, f"error:{type(e).__name__}"
                conn = None
            dt = time.perf_counter() - t0
            if a.conn == "new" and conn is not None:
                conn.close()
            with lock:
                results.append({"i": i, "max_tokens": max_tokens, "status": status, "pod": pod, "seconds": dt})
        if conn is not None:
            conn.close()

    t_start = time.perf_counter()
    threads = [threading.Thread(target=worker) for _ in range(a.workers)]
    for t in threads: t.start()
    for t in threads: t.join()
    wall = time.perf_counter() - t_start
    time.sleep(0.5)
    after = {n: scrape(ip) for n, ip in pods.items()}

    ok = [r for r in results if r["status"] == 200]
    counts = Counter(r["pod"] for r in ok)
    long_counts = Counter(r["pod"] for r in ok if r["max_tokens"] == a.long_tokens)
    per_pod = {}
    for n in sorted(pods):
        per_pod[n] = {"requests": counts.get(n, 0),
                      "long_requests": long_counts.get(n, 0),
                      "generation_tokens": int(after[n]["generation_tokens"] - before[n]["generation_tokens"]),
                      "prompt_tokens": int(after[n]["prompt_tokens"] - before[n]["prompt_tokens"])}
    def max_over_mean(key):
        v = [p[key] for p in per_pod.values()]
        m = sum(v) / len(v) if v else 0
        return round(max(v) / m, 2) if m else None
    out = {
        "label": a.label, "url": a.url, "seed": a.seed, "conn": a.conn, "workers": a.workers,
        "requests": a.requests, "ok": len(ok), "errors": len(results) - len(ok),
        "long_requests": sum(1 for _, m in plan if m == a.long_tokens),
        "wall_seconds": round(wall, 2),
        "client_latency_seconds_SIMULATED": {"p50": percentile([r["seconds"] for r in ok], 0.5),
                                              "p95": percentile([r["seconds"] for r in ok], 0.95)},
        "per_pod": per_pod,
        "pods_used": sum(1 for p in per_pod.values() if p["requests"] > 0),
        "requests_max_over_mean": max_over_mean("requests"),
        "tokens_max_over_mean": max_over_mean("generation_tokens"),
    }
    print(json.dumps(out, indent=2))

if __name__ == "__main__":
    main()
