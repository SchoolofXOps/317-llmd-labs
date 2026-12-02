#!/usr/bin/env python3
"""Replay a small, seeded open-loop traffic pattern against the simulator and record it.

Writes <out>-requests.csv (one row per request) and <out>-metrics.csv (a /metrics sample
every 0.5 s). Arrivals are open-loop: requests are sent on schedule whether or not earlier
ones have finished, which is how real users behave. Standard library only.
"""
import argparse, csv, http.client, random, re, threading, time
from urllib.parse import urlparse
from measure import one_request, build_prompt

def sample_metrics(url):
    u = urlparse(url)
    c = http.client.HTTPConnection(u.hostname, u.port or 80, timeout=5)
    c.request("GET", "/metrics")
    text = c.getresponse().read().decode()
    c.close()
    def val(name):
        m = re.search(r"^" + re.escape(name) + r"(?:\{[^}]*\})?\s+([0-9.eE+-]+)$", text, re.M)
        return float(m.group(1)) if m else 0.0
    return val("vllm:num_requests_running"), val("vllm:num_requests_waiting"), val("vllm:kv_cache_usage_perc")

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--url", default="http://localhost:18200")
    ap.add_argument("--model", default="Qwen/Qwen3-0.6B")
    ap.add_argument("--rate", type=float, required=True, help="mean arrivals per second")
    ap.add_argument("--duration", type=float, required=True, help="seconds of arrivals")
    ap.add_argument("--short-words", type=int, default=50)
    ap.add_argument("--long-words", type=int, default=3000)
    ap.add_argument("--long-fraction", type=float, default=0.0)
    ap.add_argument("--max-tokens", type=int, default=40)
    ap.add_argument("--max-num-seqs", type=int, default=4, help="slot count of the simulator, for utilisation")
    ap.add_argument("--seed", type=int, default=7)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()

    rng = random.Random(a.seed)
    t, plan = 0.0, []
    while True:
        t += rng.expovariate(a.rate)
        if t >= a.duration:
            break
        plan.append((t, rng.random() < a.long_fraction))

    rows, mrows, lock = [], [], threading.Lock()
    start = time.perf_counter()
    stop = threading.Event()

    def sampler():
        while not stop.is_set():
            run, wait, kv = sample_metrics(a.url)
            mrows.append([round(time.perf_counter() - start, 2), int(run), int(wait),
                          round(run / a.max_num_seqs * 100, 1), round(kv, 4)])
            time.sleep(0.5)

    def fire(i, at, is_long):
        words = a.long_words if is_long else a.short_words
        try:
            r = one_request(a.url, a.model, build_prompt(words, None), a.max_tokens, timeout=300)
        except Exception as e:  # record failures instead of hiding them
            r = {"prompt_tokens": "", "completion_tokens": "", "ttft_ms": "", "mean_itl_ms": "", "e2e_ms": "", "err": str(e)[:60]}
        with lock:
            rows.append([i, round(at, 2), "long" if is_long else "short", r["prompt_tokens"],
                         r["completion_tokens"], r["ttft_ms"], r["mean_itl_ms"], r["e2e_ms"], r.get("err", "")])

    st = threading.Thread(target=sampler, daemon=True)
    st.start()
    threads = []
    for i, (at, is_long) in enumerate(plan):
        delay = at - (time.perf_counter() - start)
        if delay > 0:
            time.sleep(delay)
        th = threading.Thread(target=fire, args=(i, at, is_long))
        th.start()
        threads.append(th)
    for th in threads:
        th.join()
    time.sleep(0.6)
    stop.set()
    st.join()

    rows.sort()
    with open(a.out + "-requests.csv", "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["id", "arrival_s", "class", "prompt_tokens", "completion_tokens", "ttft_ms", "mean_itl_ms", "e2e_ms", "error"])
        w.writerows(rows)
    with open(a.out + "-metrics.csv", "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["t_s", "running", "waiting", "slot_util_pct", "kv_cache_usage"])
        w.writerows(mrows)
    print(f"wrote {a.out}-requests.csv ({len(rows)} requests) and {a.out}-metrics.csv ({len(mrows)} samples)")

if __name__ == "__main__":
    main()
