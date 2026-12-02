"""probe.py - runs NEXT TO a load test, inside the loadclient pod. Standard library only.

It does two things until a stop file appears:
  1. Sampler: every --sample-interval seconds it reads each sim pod's own /metrics and records
     vllm:num_requests_waiting (queued) and vllm:num_requests_running. The highest waiting value it
     ever sees is the "highest queue depth" of the run.
  2. Probe: every --probe-interval seconds it sends ONE small STREAMING request to the same target
     as the load and records the client's time to first token (TTFT) and total time. This is the
     interactive user who arrives while the batch load is running. Each probe asks for 1 output token.

Do not call this directly. Use  bash labs/m6/mix.sh <label> <url> [spread.py options].
All latency figures are SIMULATED (they come from the simulator's latency flags).
"""
import argparse, http.client, json, os, re, threading, time
from collections import Counter
from urllib.parse import urlparse

def pct(values, q):
    s = sorted(values)
    return round(s[min(len(s) - 1, int(q * len(s)))], 3) if s else None

def read_gauge(text, name):
    m = re.search(r"^" + re.escape(name) + r"(?:\{[^}]*\})?\s+([0-9.eE+-]+)$", text, re.M)
    return float(m.group(1)) if m else 0.0

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--url", required=True)
    ap.add_argument("--pods", required=True, help="name=ip,name=ip of every sim replica")
    ap.add_argument("--label", default="run")
    ap.add_argument("--model", default="opsmate-chat")
    ap.add_argument("--stop-file", default="/tmp/m6-stop")
    ap.add_argument("--sample-interval", type=float, default=0.2)
    ap.add_argument("--probe-interval", type=float, default=0.5)
    ap.add_argument("--max-seconds", type=float, default=300)
    a = ap.parse_args()
    u = urlparse(a.url)
    host, port = u.hostname, u.port or 80
    pods = dict(p.split("=", 1) for p in a.pods.split(","))
    t0 = time.time()
    stop = lambda: os.path.exists(a.stop_file) or time.time() - t0 > a.max_seconds
    lock = threading.Lock()
    samples, probes = [], []

    def sampler():
        while not stop():
            row = {"t": round(time.time() - t0, 2)}
            for n, ip in pods.items():
                try:
                    c = http.client.HTTPConnection(ip, 8000, timeout=2)
                    c.request("GET", "/metrics")
                    text = c.getresponse().read().decode()
                    c.close()
                    row[n] = [int(read_gauge(text, "vllm:num_requests_waiting")),
                              int(read_gauge(text, "vllm:num_requests_running"))]
                except Exception:
                    row[n] = [0, 0]
            with lock:
                samples.append(row)
            time.sleep(a.sample_interval)

    def one_probe(i):
        body = json.dumps({"model": a.model, "max_tokens": 1, "stream": True,
                           "messages": [{"role": "user", "content": f"Probe {i}: reply with one word."}]})
        t = time.perf_counter()
        status, pod, ttft = 0, "none", None
        try:
            c = http.client.HTTPConnection(host, port, timeout=60)
            c.request("POST", "/v1/chat/completions", body, {"content-type": "application/json", "connection": "close"})
            r = c.getresponse()
            status, pod = r.status, r.getheader("X-Inference-Pod") or "no-header"
            while True:
                line = r.readline()
                if not line:
                    break
                if ttft is None and line.startswith(b"data:") and b"[DONE]" not in line:
                    ttft = time.perf_counter() - t
            c.close()
        except Exception as e:
            status, pod = 0, f"error:{type(e).__name__}"
        with lock:
            probes.append({"status": status, "pod": pod, "ttft": ttft, "total": time.perf_counter() - t})

    def prober():
        i, ts = 0, []
        while not stop():
            th = threading.Thread(target=one_probe, args=(i,)); th.start(); ts.append(th); i += 1
            time.sleep(a.probe_interval)
        for th in ts:
            th.join()

    th = [threading.Thread(target=sampler), threading.Thread(target=prober)]
    for x in th: x.start()
    for x in th: x.join()

    per_pod = {}
    for n in sorted(pods):
        w = [s[n][0] for s in samples]; r = [s[n][1] for s in samples]
        per_pod[n] = {"max_waiting": max(w) if w else 0, "max_running": max(r) if r else 0,
                      "mean_waiting": round(sum(w) / len(w), 2) if w else 0}
    ok = [p for p in probes if p["status"] == 200 and p["ttft"] is not None]
    out = {
        "label": a.label, "url": a.url,
        "queue": {"samples": len(samples), "max_waiting_any_pod": max((v["max_waiting"] for v in per_pod.values()), default=0),
                  "per_pod": per_pod},
        "probe": {"sent": len(probes), "ok": len(ok), "errors": len(probes) - len(ok),
                  "pods": dict(Counter(p["pod"] for p in ok)),
                  "ttft_seconds_SIMULATED": {"p50": pct([p["ttft"] for p in ok], 0.5), "p95": pct([p["ttft"] for p in ok], 0.95)},
                  "total_seconds_SIMULATED": {"p50": pct([p["total"] for p in ok], 0.5), "p95": pct([p["total"] for p in ok], 0.95)}},
    }
    print(json.dumps(out, indent=2))

if __name__ == "__main__":
    main()
