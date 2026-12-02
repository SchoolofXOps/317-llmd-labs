#!/usr/bin/env python3
"""Measure one streaming chat completion the way an operator would.

Reads the SSE stream from an OpenAI-compatible /v1/chat/completions endpoint and
reports time to first token (TTFT), inter-token latency (ITL) and end-to-end time.
Standard library only (python3 3.8+).
"""
import argparse, http.client, json, statistics, sys, time
from urllib.parse import urlparse

def build_prompt(words, text):
    return text if text else " ".join(["word"] * words)

def one_request(url, model, prompt, max_tokens, timeout=120):
    u = urlparse(url)
    body = json.dumps({
        "model": model,
        "messages": [{"role": "user", "content": prompt}],
        "max_tokens": max_tokens,
        "stream": True,
        "stream_options": {"include_usage": True},
    })
    conn = http.client.HTTPConnection(u.hostname, u.port or 80, timeout=timeout)
    t0 = time.perf_counter()
    conn.request("POST", "/v1/chat/completions", body, {"Content-Type": "application/json"})
    resp = conn.getresponse()
    if resp.status != 200:
        raise RuntimeError(f"HTTP {resp.status}: {resp.read()[:200]!r}")
    stamps, usage = [], {}
    while True:
        line = resp.readline()
        if not line:
            break
        line = line.decode().strip()
        if not line.startswith("data:"):
            continue
        data = line[5:].strip()
        if data == "[DONE]":
            break
        evt = json.loads(data)
        if evt.get("usage"):
            usage = evt["usage"]
        for ch in evt.get("choices", []):
            if ch.get("delta", {}).get("content"):
                stamps.append(time.perf_counter())
    t_end = time.perf_counter()
    conn.close()
    if not stamps:
        raise RuntimeError("stream carried no content chunks")
    gaps = [(b - a) * 1000 for a, b in zip(stamps, stamps[1:])]
    return {
        "prompt_tokens": usage.get("prompt_tokens"),
        "completion_tokens": usage.get("completion_tokens"),
        "content_chunks": len(stamps),
        "ttft_ms": round((stamps[0] - t0) * 1000, 1),
        "mean_itl_ms": round(statistics.mean(gaps), 1) if gaps else None,
        "max_itl_ms": round(max(gaps), 1) if gaps else None,
        "e2e_ms": round((t_end - t0) * 1000, 1),
    }

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--url", default="http://localhost:18200")
    ap.add_argument("--model", default="Qwen/Qwen3-0.6B")
    ap.add_argument("--words", type=int, default=6, help="prompt length in words")
    ap.add_argument("--prompt", help="literal prompt (overrides --words)")
    ap.add_argument("--max-tokens", type=int, default=40)
    ap.add_argument("--repeat", type=int, default=1)
    ap.add_argument("--json", action="store_true")
    a = ap.parse_args()
    prompt = build_prompt(a.words, a.prompt)
    for _ in range(a.repeat):
        r = one_request(a.url, a.model, prompt, a.max_tokens)
        if a.json:
            print(json.dumps(r))
        else:
            print(f"prompt_tokens={r['prompt_tokens']} completion_tokens={r['completion_tokens']} "
                  f"ttft_ms={r['ttft_ms']} mean_itl_ms={r['mean_itl_ms']} "
                  f"max_itl_ms={r['max_itl_ms']} e2e_ms={r['e2e_ms']}")

if __name__ == "__main__":
    try:
        main()
    except (RuntimeError, OSError) as e:
        sys.exit(f"measure.py: {e}")
