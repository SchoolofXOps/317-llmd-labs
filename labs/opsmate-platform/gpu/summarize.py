#!/usr/bin/env python3
"""Summarise a REAL benchmark written by ../../m2/loadgen.py (same CSV layout as the simulated runs).

usage: python3 summarize.py my-gpu-run            (reads my-gpu-run-requests.csv and my-gpu-run-metrics.csv)
Standard library only. Prints numbers for ONE GPU, ONE model, ONE run: do not generalise them.
"""
import csv, statistics, sys

def pct(vals, p):
    s = sorted(vals)
    return s[min(len(s) - 1, int(round(p / 100 * (len(s) - 1))))] if s else float("nan")

base = sys.argv[1]
req = list(csv.DictReader(open(base + "-requests.csv")))
met = list(csv.DictReader(open(base + "-metrics.csv")))
ok = [r for r in req if not r["error"]]
ttft = [float(r["ttft_ms"]) for r in ok]
itl = [float(r["mean_itl_ms"]) for r in ok if r["mean_itl_ms"]]
toks = sum(int(r["completion_tokens"] or 0) for r in ok)
span = max((float(r["arrival_s"]) + float(r["e2e_ms"]) / 1000) for r in ok) if ok else 0
print(f"run                 : {base}  (REAL GPU, one run; not a benchmark of the model)")
print(f"requests            : {len(req)} sent, {len(ok)} ok, {len(req) - len(ok)} failed")
print(f"TTFT ms             : p50 {pct(ttft, 50):.0f}   p95 {pct(ttft, 95):.0f}   max {max(ttft):.0f}")
print(f"mean ITL ms         : p50 {pct(itl, 50):.1f}   p95 {pct(itl, 95):.1f}")
print(f"output tokens/s     : {toks / span:.1f}  (all requests, over {span:.0f} s)" if span else "output tokens/s     : n/a")
print(f"max running/waiting : {max(int(m['running']) for m in met)} / {max(int(m['waiting']) for m in met)}")
print(f"max kv_cache_usage  : {max(float(m['kv_cache_usage']) for m in met):.3f}  (fraction of KV blocks in use, 0 to 1)")
