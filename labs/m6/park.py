"""park.py - build ONE known pool state, then send 12 traced requests and record who got them. Runs in the loadclient pod.

State: pod BUSY is kept loaded by 7 workers that send long requests straight to its own IP, so it runs 4 and queues 3 (max-num-seqs is 4).
The other pods are idle. While that lasts, 12 short requests go through the gateway one at a time, each with
its own x-request-id (<prefix>-1, <prefix>-2, ...). The output says which pod answered each one.
Do not call this directly. Use  bash labs/m6/park.sh <prefix>.
"""
import argparse, http.client, json, threading, time

def post(host, port, body, headers, timeout=60):
    c = http.client.HTTPConnection(host, port, timeout=timeout)
    h = {"content-type": "application/json", "connection": "close"}; h.update(headers)
    c.request("POST", "/v1/chat/completions", json.dumps(body), h)
    r = c.getresponse(); r.read(); c.close()
    return r.status, r.getheader("X-Inference-Pod")

ap = argparse.ArgumentParser()
ap.add_argument("--busy-name", required=True); ap.add_argument("--busy-ip", required=True)
ap.add_argument("--gateway", default="inference-gateway"); ap.add_argument("--prefix", required=True)
ap.add_argument("--n", type=int, default=12); ap.add_argument("--long", type=int, default=7)
a = ap.parse_args()

done = threading.Event()
def hold(i):
    while not done.is_set():   # each worker keeps ONE request open on the busy pod, so the queue stays at 3
        post(a.busy_ip, 8000, {"model": "opsmate-chat", "max_tokens": 120, "ignore_eos": True,
             "messages": [{"role": "user", "content": f"Direct load {i}: write a long answer."}]}, {})
ths = [threading.Thread(target=hold, args=(i,)) for i in range(a.long)]
for t in ths: t.start()
time.sleep(1.0)   # let the pod's own metrics show the queue, and the router scrape it
picks = []
for i in range(1, a.n + 1):
    st, pod = post(a.gateway, 80, {"model": "opsmate-chat", "max_tokens": 4,
                   "messages": [{"role": "user", "content": f"Traced request {i}: say hello."}]},
                   {"x-request-id": f"{a.prefix}-{i}"})
    picks.append({"id": f"{a.prefix}-{i}", "status": st, "pod": pod})
done.set()
for t in ths: t.join()
print(json.dumps({"busy_pod": a.busy_name, "answers": picks,
                  "busy_pod_answers": sum(1 for p in picks if p["pod"] == a.busy_name),
                  "other_pods_answers": sum(1 for p in picks if p["pod"] != a.busy_name)}))
