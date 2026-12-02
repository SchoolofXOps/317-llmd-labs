#!/usr/bin/env python3
"""mix_client.py - a seeded mix of SHORT and LONG prompts, run inside the loadclient pod. Standard library only.
Prints one JSON document on stdout. Do not call this directly: use  bash labs/m8/run.sh <label> <url> [options].

Every prompt is new text (a random salt per run plus the request number), so no cache can answer it. That keeps the
question narrow: does the fleet split the request into a prefill and a decode, and what does that cost?
Which requests are short and which are long is fixed by --seed. Per request it records the class, the pod that
answered (X-Inference-Pod), the time to the first streamed chunk (TTFT) and the total time. Before and after the run it reads the
decode sidecars' counters, so it can say how many requests were split into prefill + decode.
All latency figures are SIMULATED (the simulator's timing flags), not GPU timings.
"""
import argparse, http.client, json, random, re, threading, time
from collections import Counter
from urllib.parse import urlparse

def pct(v, q):
    s = sorted(v)
    return round(s[min(len(s) - 1, int(q * len(s)))], 3) if s else None

def metric_sum(text, name, label=None):
    tot = 0.0
    for m in re.finditer(r"^" + re.escape(name) + r"(\{[^}]*\})?\s+([0-9.eE+-]+)$", text, re.M):
        if label is None or label in (m.group(1) or ""): tot += float(m.group(2))
    return tot

def read_counters(decode_ips):
    split = total = 0.0
    for ip in decode_ips:
        try:
            c = http.client.HTTPConnection(ip, 9100, timeout=3); c.request("GET", "/metrics"); t = c.getresponse().read().decode(); c.close()
            split += metric_sum(t, "llm_d_disagg_sidecar_disagg_requests_total", 'disagg_type="prefill-decode"')
            total += metric_sum(t, "llm_d_disagg_sidecar_requests_total")
        except Exception: pass
    return split, total

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--url", required=True)
    ap.add_argument("--label", default="run")
    ap.add_argument("--model", default="opsmate-chat")
    ap.add_argument("--requests", type=int, default=120)
    ap.add_argument("--workers", type=int, default=6)
    ap.add_argument("--short-words", type=int, default=6)
    ap.add_argument("--long-words", type=int, default=120)
    ap.add_argument("--long-share", type=float, default=0.5)
    ap.add_argument("--max-tokens", type=int, default=16)
    ap.add_argument("--seed", type=int, default=7)
    ap.add_argument("--decode-ips", default="", help="comma-separated pod IPs of the decode pods (sidecar metrics on :9100)")
    a = ap.parse_args()
    salt = "%06d" % random.SystemRandom().randrange(10**6)
    u = urlparse(a.url); host, port = u.hostname, u.port or 80
    ips = [x for x in a.decode_ips.split(",") if x]
    rng = random.Random(a.seed)
    plan = [(i, "long" if rng.random() < a.long_share else "short") for i in range(a.requests)]
    jobs = list(reversed(plan)); lock = threading.Lock(); results = []

    def prompt(i, cls):
        n = a.long_words if cls == "long" else a.short_words
        return f"Context mix-{salt}-{i}. " + " ".join(f"mix-{j:04d}" for j in range(n)) + " End of context."

    def worker():
        while True:
            with lock:
                if not jobs: return
                i, cls = jobs.pop()
            body = json.dumps({"model": a.model, "max_tokens": a.max_tokens, "stream": True,
                               "stream_options": {"include_usage": True}, "prompt": prompt(i, cls)})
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
                results.append({"i": i, "cls": cls, "status": status, "pod": pod, "ttft": ttft,
                                "total": time.perf_counter() - t, "prompt": usage.get("prompt_tokens", 0)})

    # Right after the router pod is replaced the gateway can answer HTTP 500 for a few seconds. Wait for three good answers
    # in a row, so that wait is not counted as load.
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
    s0, t0c = read_counters(ips)
    t0 = time.perf_counter()
    ws = [threading.Thread(target=worker) for _ in range(a.workers)]
    for w in ws: w.start()
    for w in ws: w.join()
    wall = time.perf_counter() - t0
    s1, t1c = read_counters(ips)
    ok = [r for r in results if r["status"] == 200]
    def cls_stats(c):
        rows = [r for r in ok if r["cls"] == c]; tt = [r["ttft"] for r in rows if r["ttft"] is not None]; tot = [r["total"] for r in rows]
        return {"n": len(rows), "mean_prompt_tokens": round(sum(r["prompt"] for r in rows) / len(rows)) if rows else 0,
                "ttft_p50": pct(tt, 0.5), "ttft_p95": pct(tt, 0.95), "total_p50": pct(tot, 0.5), "total_p95": pct(tot, 0.95)}
    out = {"label": a.label, "url": a.url, "salt": salt, "seed": a.seed, "workers": a.workers, "requests": a.requests,
           "long_share": a.long_share, "max_tokens": a.max_tokens, "ok": len(ok), "errors": len(results) - len(ok),
           "failed_statuses": dict(Counter(f"{r['status']}" for r in results if r["status"] != 200)),
           "wall_seconds": round(wall, 2), "requests_per_second": round(len(ok) / wall, 2) if wall else None, "preflight": preflight,
           "per_pod_requests": dict(sorted(Counter(r["pod"] for r in ok).items())),
           "sidecars_seen": int(t1c - t0c) if ips else None, "split_into_prefill_and_decode": int(s1 - s0) if ips else None,
           "short": cls_stats("short"), "long": cls_stats("long"),
           "latency_note": "SIMULATED: the simulator's timing flags, not GPU timings"}
    print(json.dumps(out, indent=2))

if __name__ == "__main__":
    main()
