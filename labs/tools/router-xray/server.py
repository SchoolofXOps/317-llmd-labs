#!/usr/bin/env python3
"""router-xray: a small, read-only, local server for the course's live router visualizer.

* Binds to 127.0.0.1 only, answers only GET, rejects any Host header that is not localhost or 127.0.0.1.
* Talks to the cluster ONLY through the fixed kubectl commands in this file (get, logs, get --raw).
  No user-supplied text ever reaches a command line, and nothing is run through a shell.
* Always uses --context kind-opsmate. It never falls back to your current context.
* Does no work while no page is open: every call is made on behalf of a page request and cached for a few seconds.
Standard library only.
"""
import argparse
import http.server
import json
import os
import re
import shutil
import signal
import socket
import subprocess
import sys
import threading
import time
from urllib.parse import urlparse, parse_qs

import xray_parse as xp

HERE = os.path.dirname(os.path.abspath(__file__))
CONTEXT = "kind-opsmate"
NS = "opsmate"
ROUTER_LABEL = "llm-d-router-gateway=opsmate-epp"
SIM_LABEL = "app=sim"
SIM_METRICS_PORT = "8000"
KUBECTL_TIMEOUT = 12
FIRST_TAIL = 30000
MAX_DECISIONS = 1000
TTL_STATE, TTL_LOGS, TTL_NOW = 3.0, 2.0, 4.0
NAME_OK = re.compile(r"^[a-z0-9]([-a-z0-9.]*[a-z0-9])?$")
HOSTS = {"localhost", "127.0.0.1"}

_children = set()
_children_lock = threading.Lock()
STATS = {"kubectl_calls": 0, "kubectl_ms": 0.0, "log_bytes": 0, "metric_calls": 0, "started": time.time()}
KUBECTL = shutil.which("kubectl") or "kubectl"


# ------------------------------------------------------------------ kubectl (the only way to reach the cluster)

class KubeError(Exception):
    def __init__(self, kind):
        super().__init__(kind)
        self.kind = kind


def _classify(stderr):
    s = (stderr or "").lower()
    if "context" in s and "does not exist" in s:
        return "context_missing"
    if "doesn't have a resource type" in s or "the server doesn't have" in s:
        return "stack_missing"
    if "forbidden" in s:
        return "forbidden"
    if "not found" in s:
        return "not_found"
    if any(x in s for x in ("unable to connect", "connection refused", "timeout", "dial tcp", "no route", "eof", "tls")):
        return "unreachable"
    return "error"


def _kubectl(argv, timeout=KUBECTL_TIMEOUT):
    """Run one fixed kubectl command. argv is built only from constants and validated names."""
    full = [KUBECTL, "--context", CONTEXT] + argv
    t0 = time.time()
    p = subprocess.Popen(full, stdout=subprocess.PIPE, stderr=subprocess.PIPE, stdin=subprocess.DEVNULL, shell=False)
    with _children_lock:
        _children.add(p)
    try:
        out, err = p.communicate(timeout=timeout)
    except subprocess.TimeoutExpired:
        p.kill()
        p.communicate()
        raise KubeError("unreachable")
    finally:
        with _children_lock:
            _children.discard(p)
        STATS["kubectl_calls"] += 1
        STATS["kubectl_ms"] += (time.time() - t0) * 1000
    return p.returncode, out, err.decode("utf-8", "replace")


def kubectl_state():
    rc, out, err = _kubectl(["-n", NS, "get",
                             "gateways.gateway.networking.k8s.io,httproutes.gateway.networking.k8s.io,"
                             "inferencepools.inference.networking.k8s.io,deployments.apps,pods,configmaps",
                             "-o", "json"])
    if rc != 0 and not out.strip():
        raise KubeError(_classify(err))
    try:
        return json.loads(out)
    except ValueError:
        raise KubeError("error")


def kubectl_logs(pod, since_ts):
    assert NAME_OK.match(pod)
    argv = ["-n", NS, "logs", pod]
    if since_ts and re.match(r"^\d{4}-\d\d-\d\dT[\d:.]+Z$", since_ts):
        argv += ["--since-time", since_ts]
    else:
        argv += ["--tail=%d" % FIRST_TAIL]
    rc, out, err = _kubectl(argv, timeout=60)
    if rc != 0:
        raise KubeError(_classify(err))
    STATS["log_bytes"] += len(out)
    return out.decode("utf-8", "replace")


def kubectl_pod_metrics(pod):
    assert NAME_OK.match(pod)
    STATS["metric_calls"] += 1
    rc, out, err = _kubectl(["-n", NS, "get", "--raw",
                             "/api/v1/namespaces/%s/pods/%s:%s/proxy/metrics" % (NS, pod, SIM_METRICS_PORT)], timeout=6)
    if rc != 0:
        raise KubeError(_classify(err))
    return out.decode("utf-8", "replace")


# ------------------------------------------------------------------ state

def _cond(conds, typ):
    for c in conds or []:
        if c.get("type") == typ:
            return c.get("status")
    return None


def _parent_cond(obj, typ):
    parents = ((obj or {}).get("status") or {}).get("parents") or []
    for p in parents:
        v = _cond(p.get("conditions"), typ)
        if v is not None:
            return v
    return None


def _pod_ready(p):
    cs = (p.get("status") or {}).get("containerStatuses") or []
    return bool(cs) and all(c.get("ready") for c in cs)


def _pod_info(p):
    return {"name": p["metadata"]["name"], "phase": (p.get("status") or {}).get("phase"), "ready": _pod_ready(p),
            "deleting": bool(p["metadata"].get("deletionTimestamp")),
            "start": (p.get("status") or {}).get("startTime"),
            "restarts": sum(c.get("restartCount", 0) for c in (p.get("status") or {}).get("containerStatuses") or [])}


def _latest_cm_time(cm):
    ts = [m.get("time") for m in (cm.get("metadata") or {}).get("managedFields") or [] if m.get("time")]
    return max(ts) if ts else (cm.get("metadata") or {}).get("creationTimestamp")


def build_state(raw):
    items = raw.get("items") or []

    def pick(kind, name=None):
        return [i for i in items if i.get("kind") == kind and (name is None or i["metadata"]["name"] == name)]

    gw = (pick("Gateway", "inference-gateway") or [None])[0]
    rt = (pick("HTTPRoute", "opsmate") or [None])[0]
    pool = (pick("InferencePool", "opsmate") or [None])[0]
    dep = (pick("Deployment", "opsmate-epp") or [None])[0]
    sim_dep = (pick("Deployment", "sim") or [None])[0]
    cm = (pick("ConfigMap", "opsmate-epp") or [None])[0]
    pods = pick("Pod")

    def labelled(p, sel):
        k, v = sel.split("=")
        return ((p["metadata"].get("labels") or {}).get(k)) == v

    routers = [_pod_info(p) for p in pods if labelled(p, ROUTER_LABEL)]
    sims = [_pod_info(p) for p in pods if labelled(p, SIM_LABEL)]
    st = {"gateway": None if gw is None else {"accepted": _cond((gw.get("status") or {}).get("conditions"), "Accepted"),
                                              "programmed": _cond((gw.get("status") or {}).get("conditions"), "Programmed")},
          "route": None if rt is None else {"accepted": _parent_cond(rt, "Accepted"), "resolved": _parent_cond(rt, "ResolvedRefs")},
          "pool": None if pool is None else {"accepted": _parent_cond(pool, "Accepted"), "resolved": _parent_cond(pool, "ResolvedRefs")},
          "router": {"exists": dep is not None, "desired": ((dep or {}).get("spec") or {}).get("replicas"),
                     "ready": ((dep or {}).get("status") or {}).get("readyReplicas") or 0, "pods": routers,
                     "config_file": None, "policy": None, "log_level": None},
          "sims": {"desired": ((sim_dep or {}).get("spec") or {}).get("replicas"), "pods": sims}}
    cfg = {"file": None, "text": None, "cm_time": None}
    if dep:
        try:
            args = dep["spec"]["template"]["spec"]["containers"][0].get("args") or []
        except (KeyError, IndexError):
            args = []
        for i, a in enumerate(args):
            if a == "--config-file" and i + 1 < len(args):
                cfg["file"] = args[i + 1]
            elif a.startswith("--config-file="):
                cfg["file"] = a.split("=", 1)[1]
            elif a.startswith("--v="):
                st["router"]["log_level"] = a[4:]
            elif a == "--v" and i + 1 < len(args):
                st["router"]["log_level"] = args[i + 1]
        st["router"]["config_file"] = os.path.basename(cfg["file"]) if cfg["file"] else None
        st["router"]["policy"] = xp.policy_name(cfg["file"])
    if cm and cfg["file"]:
        cfg["text"] = (cm.get("data") or {}).get(os.path.basename(cfg["file"]))
        cfg["cm_time"] = _latest_cm_time(cm)
    return st, cfg


# ------------------------------------------------------------------ the engine (cached, on demand)

class Engine:
    def __init__(self):
        self.lock = threading.RLock()
        self.asm = xp.Assembler(max_decisions=MAX_DECISIONS)
        self.cache = {}
        self.last_ts = {}        # router pod -> newest log timestamp read
        self.snap = {}           # router pod -> {file, text, cm_time, start} as first seen by this tool
        self.state = None
        self.cfg = None
        self.err = None          # classification of the last failed state read
        self.logerr = None
        self.metrics = {}        # sim pod -> {waiting, running, at}

    def _fresh(self, name, ttl):
        c = self.cache.get(name)
        return c is not None and time.time() - c < ttl

    def refresh_state(self):
        with self.lock:
            if self._fresh("state", TTL_STATE):
                return
            try:
                st, cfg = build_state(kubectl_state())
                self.state, self.cfg, self.err = st, cfg, None
                for p in st["router"]["pods"]:
                    if p["name"] not in self.snap:
                        self.snap[p["name"]] = {"file": cfg["file"], "text": cfg["text"], "cm_time": cfg["cm_time"],
                                                "start": p["start"]}
            except KubeError as e:
                self.err = e.kind
            self.cache["state"] = time.time()

    def refresh_logs(self):
        with self.lock:
            if self._fresh("logs", TTL_LOGS) or not self.state:
                return
            self.logerr = None
            for p in self.state["router"]["pods"]:
                if p["phase"] not in ("Running", "Succeeded") and not p["ready"]:
                    continue
                try:
                    text = kubectl_logs(p["name"], self.last_ts.get(p["name"]))
                except KubeError as e:
                    self.logerr = e.kind
                    continue
                for line in text.splitlines():
                    if line.startswith("{"):
                        self.asm.feed(line, p["name"])
                newest = self.asm.newest(p["name"])
                if newest:
                    self.last_ts[p["name"]] = newest
            self.cache["logs"] = time.time()

    def refresh_now(self):
        """Live waiting/running per sim pod, read through the API server's pod proxy. These are values NOW."""
        with self.lock:
            if self._fresh("now", TTL_NOW) or not self.state:
                return
            out = {}
            for p in self.state["sims"]["pods"]:
                if p["deleting"] or not p["ready"]:
                    continue
                try:
                    txt = kubectl_pod_metrics(p["name"])
                except KubeError:
                    continue
                rec = {"at": time.time()}
                for key, rx in (("waiting", r"^vllm:num_requests_waiting(?:\{[^}]*\})?\s+([0-9.eE+-]+)"),
                                ("running", r"^vllm:num_requests_running(?:\{[^}]*\})?\s+([0-9.eE+-]+)")):
                    m = re.search(rx, txt, re.M)
                    rec[key] = float(m.group(1)) if m else None
                out[p["name"]] = rec
            self.metrics = out
            self.cache["now"] = time.time()

    # ---- views

    def _policy_of(self, source):
        s = self.snap.get(source)
        return xp.policy_name(s["file"]) if s else None

    def snapshot(self, view, key):
        self.refresh_state()
        if self.state and self.state["router"]["pods"]:
            self.refresh_logs()
        if view == "scores":
            self.refresh_now()
        with self.lock:
            out = {"now": time.time(), "error": self.err, "log_error": self.logerr, "state": self.state,
                   "server": {"kubectl_calls": STATS["kubectl_calls"]}}
            ds = self.asm.decisions()
            slim = []
            for d in ds:
                slim.append({"key": d["key"], "request_id": (d["request_id"] or "")[:128], "ts": d["ts"], "chosen": d["chosen"],
                             "complete": d["complete"], "before": len(d["candidates_before"]), "remaining": d["remaining"],
                             "source": d["source"], "policy": self._policy_of(d["source"]), "picker": d["picker"],
                             "scorers": list(d["scores"])})
            out["decisions"] = slim[-300:]
            out["decision_total"] = len(slim)
            cur = {p["name"] for p in (self.state or {"router": {"pods": []}})["router"]["pods"]}
            out["router_pods_now"] = sorted(cur)
            if view == "scores":
                out["selected"] = self._explain(ds, key)
                out["pods_now"] = {k: {"waiting": v["waiting"], "running": v["running"]} for k, v in self.metrics.items()}
            return out

    def _explain(self, ds, key):
        if not ds:
            return None
        d = None
        if key:
            d = next((x for x in ds if x["key"] == key), None)
            if d is None:
                return {"missing": True, "key": key}
        if d is None:
            done = [x for x in ds if x["complete"]]
            d = (done or ds)[-1]
        snap = self.snap.get(d["source"])
        cfg_text = snap["text"] if snap else None
        config = xp.parse_epp_config(cfg_text)
        ex = xp.explain(d, config)
        cur = self.cfg or {}
        started = (snap or {}).get("start")
        may_differ = []
        cur_pods = [p["name"] for p in (self.state or {"router": {"pods": []}})["router"]["pods"]]
        if d["source"] not in cur_pods:
            may_differ.append("from_earlier_router")
        if snap and cur.get("text") is not None and cur.get("file") == snap["file"] and cur["text"] != snap["text"]:
            may_differ.append("configmap_changed_since_seen")
        if snap and started and snap.get("cm_time") and snap["cm_time"] > started:
            may_differ.append("configmap_newer_than_router_start")
        if snap is None:
            may_differ.append("no_snapshot")
        return {"key": d["key"], "request_id": (d["request_id"] or "")[:128], "ts": d["ts"], "complete": d["complete"],
                "source": d["source"], "policy": xp.policy_name(snap["file"]) if snap else None,
                "config_file": os.path.basename(snap["file"]) if snap and snap["file"] else None,
                "profile": d["profile"], "picker": d["picker"], "filters": d["filters"], "remaining": d["remaining"],
                "config_found": config is not None, "may_differ": may_differ, "explain": ex,
                "is_latest": d["key"] == ds[-1]["key"]}


ENGINE = Engine()


# ------------------------------------------------------------------ HTTP

CSP = ("default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; connect-src 'self'; "
       "img-src data:; base-uri 'none'; form-action 'none'; frame-ancestors 'none'")


class Handler(http.server.BaseHTTPRequestHandler):
    server_version = "router-xray"
    sys_version = ""
    protocol_version = "HTTP/1.1"

    def log_message(self, *a):
        pass

    def _send(self, code, body, ctype="application/json; charset=utf-8", extra=None):
        if isinstance(body, str):
            body = body.encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.send_header("X-Content-Type-Options", "nosniff")
        self.send_header("Referrer-Policy", "no-referrer")
        self.send_header("Content-Security-Policy", CSP)
        for k, v in (extra or {}).items():
            self.send_header(k, v)
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    def _host_ok(self):
        h = (self.headers.get("Host") or "").strip().lower()
        if h.startswith("["):
            return False
        name = h.rsplit(":", 1)[0] if ":" in h else h
        return name in HOSTS

    def _guard(self):
        if not self._host_ok():
            self._send(403, '{"error":"host not allowed"}')
            return False
        if self.headers.get("Sec-Fetch-Site") not in (None, "same-origin", "none"):
            self._send(403, '{"error":"cross-site request refused"}')
            return False
        return True

    def _reject_method(self):
        self._send(405, '{"error":"read-only: only GET is allowed"}', extra={"Allow": "GET, HEAD"})

    do_POST = do_PUT = do_DELETE = do_PATCH = do_OPTIONS = _reject_method

    def do_HEAD(self):
        self.do_GET()

    def do_GET(self):
        if not self._guard():
            return
        u = urlparse(self.path)
        if u.path in ("/", "/index.html"):
            try:
                with open(os.path.join(HERE, "index.html"), "rb") as f:
                    self._send(200, f.read(), "text/html; charset=utf-8")
            except OSError:
                self._send(500, '{"error":"index.html missing"}')
            return
        if u.path == "/api/snapshot":
            q = parse_qs(u.query)
            view = (q.get("view") or ["picks"])[0]
            if view not in ("picks", "scores"):
                view = "picks"
            key = (q.get("key") or [""])[0][:200]
            try:
                self._send(200, json.dumps(ENGINE.snapshot(view, key)))
            except Exception:  # never leak a traceback or a path to the page
                self._send(500, '{"error":"internal"}')
            return
        if u.path == "/api/stats":
            self._send(200, json.dumps(dict(STATS, uptime_s=round(time.time() - STATS["started"], 1))))
            return
        self._send(404, '{"error":"not found"}')


class Server(http.server.ThreadingHTTPServer):
    daemon_threads = True
    allow_reuse_address = True  # a restart right after Ctrl-C must not hit TIME_WAIT; a live listener still blocks the bind
    request_queue_size = 16


def kill_children():
    with _children_lock:
        kids = list(_children)
    for p in kids:
        try:
            p.kill()
        except OSError:
            pass


def main():
    ap = argparse.ArgumentParser(description="router-xray: read-only live view of the opsmate router")
    ap.add_argument("--port", type=int, default=8765, help="local port (default 8765)")
    a = ap.parse_args()
    if not (1 <= a.port <= 65535):
        print("error: --port must be between 1 and 65535", file=sys.stderr)
        return 2
    try:
        srv = Server(("127.0.0.1", a.port), Handler)
    except OSError as e:
        print("error: cannot listen on 127.0.0.1:%d (%s). Is another program using that port? Try: --port %d"
              % (a.port, e.strerror or e, a.port + 1), file=sys.stderr)
        return 1

    def stop(*_):
        threading.Thread(target=srv.shutdown, daemon=True).start()

    signal.signal(signal.SIGINT, stop)
    signal.signal(signal.SIGTERM, stop)
    print("router-xray is running (read-only, watching kube-context %s, namespace %s)" % (CONTEXT, NS))
    print("open  http://localhost:%d/" % a.port)
    print("stop  Ctrl-C")
    sys.stdout.flush()
    try:
        srv.serve_forever(poll_interval=0.25)
    finally:
        kill_children()
        srv.server_close()
        print("router-xray stopped")
    return 0


if __name__ == "__main__":
    sys.exit(main())
