#!/usr/bin/env python3
"""End-state assertions for the M2 lab. Standard library only.

usage: python3 check_results.py scenarios | per-token | constant | batching | prefix | eviction | kvmath
Run from labs/m2/ (the lab's working directory) or pass the directory as argv[2].
"""
import csv, os, re, statistics, sys

def pct(v, p):
    s = sorted(v)
    return s[min(len(s) - 1, int(round(p / 100 * (len(s) - 1))))]

def ttft(base):
    rows = [r for r in csv.DictReader(open(base + "-requests.csv")) if not r["error"]]
    met = list(csv.DictReader(open(base + "-metrics.csv")))
    t = [float(r["ttft_ms"]) for r in rows]
    busy = [float(m["slot_util_pct"]) for m in met if float(m["slot_util_pct"]) > 0]
    return t, statistics.mean(busy), max(int(m["waiting"]) for m in met)

def parse(path):
    out = []
    for line in open(path):
        d = dict(kv.split("=") for kv in line.split())
        out.append({k: (None if v == "None" else float(v)) for k, v in d.items()})
    return out

def main():
    what = sys.argv[1]
    if len(sys.argv) > 2:
        os.chdir(sys.argv[2])
    ok = True
    if what == "scenarios":
        ta, ua, wa = ttft("scenario-a")
        tb, ub, wb = ttft("scenario-b")
        ok = ua >= 90 and wa >= 10 and pct(ta, 95) >= 3000          # saturated, queue builds, tail bad
        ok = ok and ub <= 80 and statistics.median(tb) < 1000 and pct(tb, 95) >= 3000  # utilisation fine, median fine, tail bad
        print(f"A util={ua:.0f}% queue={wa} p95={pct(ta,95):.0f}ms | B util={ub:.0f}% p50={statistics.median(tb):.0f}ms p95={pct(tb,95):.0f}ms")
    elif what == "batching":
        # results/batching.txt: "concurrent=N" header lines followed by measure.py lines
        groups, cur = {}, None
        for line in open("results/batching.txt"):
            if line.startswith("concurrent="):
                cur = int(line.split("=")[1]); groups[cur] = []
            elif cur is not None and "mean_itl_ms=" in line:
                v = dict(kv.split("=") for kv in line.split())["mean_itl_ms"]
                if v != "None":
                    groups[cur].append(float(v))
        lo, hi = statistics.median(groups[min(groups)]), statistics.median(groups[max(groups)])
        ok = hi >= 1.8 * lo
        print(f"median ITL at concurrency {min(groups)}: {lo:.0f} ms; at {max(groups)}: {hi:.0f} ms")
    elif what == "prefix":
        v = [float(dict(kv.split("=") for kv in l.split())["ttft_ms"]) for l in open("results/prefix.txt")]
        ok = v[0] >= 5 * v[-1]
        print(f"cold TTFT {v[0]:.0f} ms, warm TTFT {v[-1]:.0f} ms")
    elif what == "eviction":
        v = [float(dict(kv.split("=") for kv in l.split())["ttft_ms"]) for l in open("results/eviction.txt")]
        ok = len(v) == 7 and v[6] >= 500   # the first document was evicted, so it prefills again
        print(f"first pass {v[0]:.0f} ms ... repeat of document 1: {v[6]:.0f} ms")
    elif what == "kvmath":
        out = os.popen("python3 kvmath.py --layers 32 --kv-heads 8 --head-dim 128 --weights-gib 15").read()
        ok = "131072 bytes" in out
        print(out.strip().splitlines()[1])
    else:
        rows = parse(f"results/{what}.txt")
        short = [r["ttft_ms"] for r in rows if r["prompt_tokens"] < 50]
        long_ = [r["ttft_ms"] for r in rows if r["prompt_tokens"] > 2000]
        itl = [r["mean_itl_ms"] for r in rows if r["mean_itl_ms"] is not None]
        ratio = statistics.median(long_) / statistics.median(short)
        if what == "per-token":
            ok = ratio >= 20          # prefill cost scales with prompt length
        else:
            ok = ratio < 2            # fixed TTFT hides prompt length
        ok = ok and 30 <= statistics.median(itl) <= 60   # ITL stays near the configured 40 ms
        print(f"{what}: long/short TTFT ratio={ratio:.1f} median ITL={statistics.median(itl):.1f}ms")
    print("PASS" if ok else "FAIL")
    sys.exit(0 if ok else 1)

if __name__ == "__main__":
    main()
