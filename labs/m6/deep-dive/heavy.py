"""heavy.py - one heavy request is already running; where do the next 12 small ones go? Runs in the loadclient pod.

Kinds of the heavy request (it asks for 300 output tokens and ignores end-of-text, so it runs for about 6 seconds):
  prompt : a long prompt (about 3,000 characters, roughly 750 estimated tokens)
  output : a tiny prompt
After 0.7 s it reads, for every pod, the pod's own queue gauges and the router's in-flight counters, then sends
12 small requests through the gateway, one at a time. Prints one JSON line.
Do not call this directly. Use  bash labs/m6/deep-dive/heavy.sh <kind>.
"""
import argparse, http.client, json, re, threading, time

ap = argparse.ArgumentParser()
ap.add_argument("--kind", choices=["prompt", "output"], required=True)
ap.add_argument("--pods", required=True)          # name=ip,name=ip
ap.add_argument("--gateway", default="inference-gateway")
ap.add_argument("--router", default="opsmate-epp")
ap.add_argument("--n", type=int, default=12)
a = ap.parse_args()
pods = dict(p.split("=", 1) for p in a.pods.split(","))

def post(body, timeout=60):
    c = http.client.HTTPConnection(a.gateway, 80, timeout=timeout)
    c.request("POST", "/v1/chat/completions", json.dumps(body), {"content-type": "application/json", "connection": "close"})
    r = c.getresponse(); r.read(); c.close()
    return r.getheader("X-Inference-Pod")

def get(host, port, path):
    c = http.client.HTTPConnection(host, port, timeout=5)
    c.request("GET", path); t = c.getresponse().read().decode(); c.close(); return t

def gauge(text, name):
    m = re.search(r"^" + re.escape(name) + r"(?:\{[^}]*\})?\s+([0-9.eE+-]+)$", text, re.M)
    return int(float(m.group(1))) if m else 0

prompt = ("Read this incident log and summarise it. " + "disk latency rose on node " * 120) if a.kind == "prompt" else "Write a long answer."
heavy = {"pod": None}
def run_heavy():
    heavy["pod"] = post({"model": "opsmate-chat", "max_tokens": 300, "ignore_eos": True,
                         "messages": [{"role": "user", "content": prompt}]})
th = threading.Thread(target=run_heavy); th.start()
time.sleep(0.7)

snap = {}
router_metrics = get(a.router, 9090, "/metrics")
for n, ip in pods.items():
    t = get(ip, 8000, "/metrics")
    tok = re.search(r'^llm_d_epp_inflight_tokens\{[^}]*endpoint_name="' + re.escape(n) + r'[^}]*\}\s+([0-9.eE+-]+)$', router_metrics, re.M)
    snap[n[-5:]] = {"waiting": gauge(t, "vllm:num_requests_waiting"), "running": gauge(t, "vllm:num_requests_running"),
                    "router_inflight_tokens": int(float(tok.group(1))) if tok else 0}
answers = [post({"model": "opsmate-chat", "max_tokens": 4, "messages": [{"role": "user", "content": f"Small request {i}: say hello."}]})
           for i in range(1, a.n + 1)]
th.join()
hp = heavy["pod"]
print(json.dumps({"kind": a.kind, "heavy_pod": hp[-5:] if hp else None, "at_0.7s": snap,
                  "small_requests": a.n, "small_on_heavy_pod": sum(1 for x in answers if x == hp)}))
