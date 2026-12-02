#!/usr/bin/env python3
"""depth.py - what does the router's index treat as a match? Runs in the loadclient pod; prints one JSON document.

Builds a prompt of two halves, A then B (about 14 blocks in all), and puts three different things in the pods' caches DIRECTLY:
  pod X  holds the first half only            (prompt A)
  pod Y  holds the SECOND half behind a different first half   (prompt C + B, C is other text)
  pod Z  holds nothing of this prompt
then asks the gateway for A + B with x-request-id <prefix>. Read the router's scores with  bash labs/m6/explain.sh <prefix>.
Do not call this directly. Use  bash labs/m7/deep-dive/depth.sh <prefix>.
"""
import argparse, http.client, json, random, time

def post(host, port, body, headers=None):
    c = http.client.HTTPConnection(host, port, timeout=120)
    h = {"content-type": "application/json", "connection": "close"}; h.update(headers or {})
    c.request("POST", "/v1/completions", json.dumps(body), h)
    r = c.getresponse(); d = json.loads(r.read()); c.close()
    return r.getheader("X-Inference-Pod"), d["usage"]["prompt_tokens"], (d["usage"].get("prompt_tokens_details") or {}).get("cached_tokens", 0)

ap = argparse.ArgumentParser()
ap.add_argument("--prefix", required=True); ap.add_argument("--pods", required=True)  # name=ip,name=ip (3 pods)
a = ap.parse_args()
pods = [p.split("=", 1) for p in a.pods.split(",")]
salt = "%06d" % random.SystemRandom().randrange(10**6); r = random.Random(salt)
vocab = "alert queue router cache prefix token block request pod node service cluster gateway policy latency budget incident review deploy rollout config secret volume ingress metric trace".split()
words = lambda n: " ".join(r.choice(vocab) for _ in range(n))
A = f"Briefing {salt}. " + words(110) + "."
B = " " + words(110) + "."
C = f"Other briefing {salt}. " + words(110) + "."
(xn, xi), (yn, yi), (zn, zi) = pods
ax = post(xi, 8000, {"model": "opsmate-chat", "max_tokens": 1, "prompt": A})
by = post(yi, 8000, {"model": "opsmate-chat", "max_tokens": 1, "prompt": C + B})
time.sleep(2)
full = post("inference-gateway", 80, {"model": "opsmate-chat", "max_tokens": 1, "prompt": A + B}, {"x-request-id": a.prefix})
print(json.dumps({"X_holds_first_half": {"pod": xn, "prompt_tokens": ax[1]},
                  "Y_holds_second_half_behind_other_text": {"pod": yn, "prompt_tokens": by[1]},
                  "Z_holds_nothing": zn,
                  "full_prompt_tokens": full[1], "full_prompt_full_blocks": full[1] // 16,
                  "router_chose": full[0], "cached_tokens_there": full[2]}))
