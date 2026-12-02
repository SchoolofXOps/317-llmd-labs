#!/usr/bin/env python3
"""Summarise a recorded scenario: utilisation, queue depth, and TTFT mean / p50 / p95.

usage: python3 analyze.py scenario-a [--chart]   (reads scenario-a-requests.csv and scenario-a-metrics.csv)
Standard library only.
"""
import csv, statistics, sys

def pct(vals, p):
    s = sorted(vals)
    return s[min(len(s) - 1, int(round(p / 100 * (len(s) - 1))))]

def load(path):
    with open(path) as f:
        return list(csv.DictReader(f))

def main():
    base = sys.argv[1]
    req = [r for r in load(base + "-requests.csv") if not r["error"]]
    met = load(base + "-metrics.csv")
    ttft = [float(r["ttft_ms"]) for r in req]
    util = [float(m["slot_util_pct"]) for m in met]
    busy = [u for u in util if u > 0]
    wait = [int(m["waiting"]) for m in met]
    print(f"scenario            : {base}  (SIMULATED numbers)")
    print(f"requests            : {len(req)}")
    print(f"slot utilisation    : mean {statistics.mean(busy):.0f}%  (while busy)")
    print(f"max waiting queue   : {max(wait)}")
    print(f"TTFT mean           : {statistics.mean(ttft):.0f} ms")
    print(f"TTFT p50 / p95      : {pct(ttft, 50):.0f} ms / {pct(ttft, 95):.0f} ms")
    for cls in ("short", "long"):
        sub = [float(r["ttft_ms"]) for r in req if r["class"] == cls]
        if sub:
            print(f"  {cls:<5} n={len(sub):<3} p50 {pct(sub, 50):.0f} ms  p95 {pct(sub, 95):.0f} ms")

def chart(base, bucket=4):
    req = [r for r in load(base + "-requests.csv") if not r["error"]]
    met = load(base + "-metrics.csv")
    end = int(max(float(m["t_s"]) for m in met)) + 1
    print(f"\n  t(s)  slot-util%                 waiting  TTFT p95 of requests that arrived in the window (ms)")
    for t0 in range(0, end, bucket):
        us = [float(m["slot_util_pct"]) for m in met if t0 <= float(m["t_s"]) < t0 + bucket]
        ws = [int(m["waiting"]) for m in met if t0 <= float(m["t_s"]) < t0 + bucket]
        tt = [float(r["ttft_ms"]) for r in req if t0 <= float(r["arrival_s"]) < t0 + bucket]
        if not us:
            continue
        u = statistics.mean(us)
        p95 = pct(tt, 95) if tt else 0
        print(f"  {t0:>4}  {'#' * int(u / 5):<20} {u:>3.0f}%  {max(ws):>3}     {'=' * int(p95 / 250):<30} {p95:.0f}")

if __name__ == "__main__":
    main()
    if len(sys.argv) > 2 and sys.argv[2] == "--chart":
        chart(sys.argv[1])
