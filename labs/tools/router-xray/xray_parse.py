"""Parsing for router-xray: the router's v=4 JSON log, and the router's plugin config.

Pure functions and one small class. No I/O, no kubectl, standard library only, so the tests can run
against captured log lines. Nothing here invents a value: a missing score stays None.
"""
import json
import re

EPS = 1e-6
_RANK = re.compile(r"-rank-\d+$")


def pod_name(raw):
    """'opsmate/sim-abc-rank-0' or 'sim-abc-rank-0' -> 'sim-abc'."""
    if not isinstance(raw, str):
        return None
    raw = raw.split("/")[-1]
    return _RANK.sub("", raw)


def _plugin_parts(p):
    """'queue-scorer/queue-scorer' -> ('queue-scorer', 'queue-scorer') = (type, name)."""
    if not isinstance(p, str):
        return None, None
    t, _, n = p.partition("/")
    return t, (n or t)


def _endpoint_names(lst):
    out = []
    if isinstance(lst, list):
        for e in lst:
            n = e.get("Name") if isinstance(e, dict) else None
            if isinstance(n, str):
                out.append(pod_name(n))
    return out


def _new(key, source, order):
    return {"key": key, "source": source, "order": order, "request_id": None, "epp_id": None, "ts": None,
            "ts_end": None, "profile": None, "filters": [], "candidates_before": [], "candidates_after": None,
            "remaining": None, "scores": {}, "scorer_types": {}, "in_flight_tokens": {}, "totals": None,
            "picker": None, "chosen": None, "complete": False}


class Assembler:
    """Collects log lines into decisions. Feeding the same line twice changes nothing."""

    def __init__(self, max_decisions=1000):
        self.max = max_decisions
        self._d = {}
        self._n = 0
        self._newest = {}

    def feed(self, line, source=""):
        if isinstance(line, bytes):
            line = line.decode("utf-8", "replace")
        if not isinstance(line, str) or not line.startswith("{"):
            return False
        try:
            o = json.loads(line)
        except ValueError:
            return False  # half line (the log can be cut anywhere) or noise
        if not isinstance(o, dict) or not isinstance(o.get("body"), str):
            return False
        ts0 = o.get("timestamp")
        if isinstance(ts0, str) and (source not in self._newest or ts0 > self._newest[source]):
            self._newest[source] = ts0
        eid = o.get("eppRequestID")
        rid = o.get("x-request-id")
        key = eid if isinstance(eid, str) and eid else (rid if isinstance(rid, str) and rid else None)
        if key is None:
            return False
        k = (source, key)
        d = self._d.get(k)
        if d is None:
            d = self._d[k] = _new(key, source, self._n)
            self._n += 1
            self._trim()
        self._apply(d, o, eid, rid)
        return True

    def _trim(self):
        while len(self._d) > self.max:
            self._d.pop(next(iter(self._d)))

    @staticmethod
    def _apply(d, o, eid, rid):
        b = o["body"]
        ts = o.get("timestamp") if isinstance(o.get("timestamp"), str) else None
        if isinstance(rid, str):
            d["request_id"] = rid
        if isinstance(eid, str):
            d["epp_id"] = eid
        if ts:
            if d["ts"] is None or ts < d["ts"]:
                d["ts"] = ts
            if d["ts_end"] is None or ts > d["ts_end"]:
                d["ts_end"] = ts
        if b == "Running scheduler profile" and isinstance(o.get("profile"), str):
            d["profile"] = o["profile"]
        elif b == "Before running filter plugins":
            d["candidates_before"] = _endpoint_names(o.get("endpoints"))
        elif b == "Running filter plugin":
            t, _ = _plugin_parts(o.get("plugin"))
            if t and t not in d["filters"]:
                d["filters"].append(t)
        elif b == "Completed running filter plugin successfully":
            names = _endpoint_names(o.get("endpoints"))
            if isinstance(o.get("endpoints"), list):
                d["candidates_after"] = names
        elif b == "Completed running filter plugins":
            if isinstance(o.get("remainingEndpoints"), int):
                d["remaining"] = o["remainingEndpoints"]
        elif b == "Calculated score":
            t, n = _plugin_parts(o.get("plugin"))
            ep = o.get("endpoint")
            pod = pod_name(ep.get("name")) if isinstance(ep, dict) else None
            sc = o.get("score")
            if n and pod and isinstance(sc, (int, float)) and not isinstance(sc, bool):
                d["scores"].setdefault(n, {})[pod] = sc
                d["scorer_types"][n] = t
        elif b == "TokenLoadScorer scoring":
            pod = pod_name(o.get("endpoint"))
            tl = o.get("tokenLoad")
            if pod and isinstance(tl, (int, float)):
                d["in_flight_tokens"][pod] = tl
        elif b == "Running picker plugin":
            t, _ = _plugin_parts(o.get("plugin"))
            if t:
                d["picker"] = t
        elif b == "Candidate pods for picking":
            tot = {}
            for e in o.get("endpoints-weighted-score") or []:
                if isinstance(e, dict) and isinstance(e.get("Endpoint"), dict) and isinstance(e.get("Score"), (int, float)):
                    pod = pod_name(e["Endpoint"].get("Name"))
                    if pod:
                        tot[pod] = e["Score"]
            d["totals"] = tot
        elif b == "Completed running picker plugin successfully":
            t, _ = _plugin_parts(o.get("plugin"))
            if t:
                d["picker"] = t
            res = o.get("result")
            tgt = res.get("TargetEndpoints") if isinstance(res, dict) else None
            if isinstance(tgt, list) and tgt and isinstance(tgt[0], dict) and isinstance(tgt[0].get("Endpoint"), dict):
                pod = pod_name(tgt[0]["Endpoint"].get("Name"))
                if pod:
                    d["chosen"] = pod
                    d["complete"] = True

    def newest(self, source):
        """Newest log timestamp seen from this router pod on ANY line (None if none). Used as the next --since-time."""
        return self._newest.get(source)

    def decisions(self):
        """Decisions that reached at least the filter stage, oldest first. Copies, safe to hand out."""
        out = [json.loads(json.dumps(d)) for d in self._d.values()
               if d["candidates_before"] or d["scores"] or d["totals"] is not None or d["chosen"]]
        out.sort(key=lambda d: d["order"])
        return out


def parse_lines(lines, source=""):
    a = Assembler()
    for l in lines:
        a.feed(l, source)
    return a.decisions()


# ---------------------------------------------------------------- config

def _scalar(s):
    s = s.strip()
    if len(s) >= 2 and s[0] == s[-1] and s[0] in "\"'":
        return s[1:-1]
    if s in ("true", "false"):
        return s == "true"
    if s in ("null", "~"):
        return None
    if s[:1] in "|>&*[{!":
        raise ValueError("unsupported yaml: " + s[:1])
    try:
        return int(s)
    except ValueError:
        pass
    try:
        return float(s)
    except ValueError:
        return s


def _strip_comment(s):
    q = None
    for i, c in enumerate(s):
        if q:
            if c == q:
                q = None
        elif c in "\"'":
            q = c
        elif c == "#" and (i == 0 or s[i - 1] in " \t"):
            return s[:i]
    return s


def _kv(t):
    m = re.match(r"^([^\s:][^:]*?):(?:\s+(.*))?$", t)
    if not m:
        raise ValueError("not a key: " + t)
    return m.group(1).strip(), (m.group(2) or "")


def _block(items, i, indent):
    if items[i][1] == "-" or items[i][1].startswith("- "):
        out = []
        while i < len(items) and items[i][0] == indent and (items[i][1] == "-" or items[i][1].startswith("- ")):
            ind, t = items[i]
            rest = t[1:].lstrip()
            if rest == "":
                i += 1
                v, i = _block(items, i, items[i][0])
            else:
                new_ind = ind + (len(t) - len(rest))
                items[i] = (new_ind, rest)
                if re.match(r"^[^\s:][^:]*?:(\s|$)", rest):
                    v, i = _block(items, i, new_ind)
                else:
                    v = _scalar(rest)
                    i += 1
            out.append(v)
        return out, i
    out = {}
    while i < len(items) and items[i][0] == indent and not (items[i][1] == "-" or items[i][1].startswith("- ")):
        k, v = _kv(items[i][1])
        i += 1
        if v == "":
            if i < len(items) and (items[i][0] > indent or
                                   (items[i][0] == indent and (items[i][1] == "-" or items[i][1].startswith("- ")))):
                out[k], i = _block(items, i, items[i][0])
            else:
                out[k] = None
        else:
            out[k] = _scalar(v)
    return out, i


def _yaml(text):
    items = []
    for raw in text.splitlines():
        s = _strip_comment(raw.replace("\t", "  ")).rstrip()
        if s.strip() and s.strip() != "---":
            items.append((len(s) - len(s.lstrip()), s.strip()))
    if not items:
        raise ValueError("empty")
    v, i = _block(items, 0, items[0][0])
    if i != len(items):
        raise ValueError("trailing content")
    return v


def parse_epp_config(text):
    """EndpointPickerConfig text -> {"plugins":[{name,type}], "profiles":{profile:[{ref,weight}]}} or None."""
    if not isinstance(text, str) or not text.strip():
        return None
    try:
        y = _yaml(text)
        if not isinstance(y, dict) or not isinstance(y.get("schedulingProfiles"), list):
            return None
        plugins = []
        for p in y.get("plugins") or []:
            if isinstance(p, dict) and isinstance(p.get("type"), str):
                plugins.append({"name": str(p.get("name") or p["type"]), "type": p["type"]})
        profiles = {}
        for sp in y["schedulingProfiles"]:
            refs = []
            for r in sp.get("plugins") or []:
                w = r.get("weight")
                refs.append({"ref": str(r["pluginRef"]), "weight": w if isinstance(w, (int, float)) and not isinstance(w, bool) else None})
            profiles[str(sp.get("name"))] = refs
        return {"plugins": plugins, "profiles": profiles}
    except (ValueError, KeyError, TypeError, AttributeError, IndexError):
        return None


def policy_name(config_file):
    """'/config/default-plugins.yaml' -> 'default'; '/config/load-aware.yaml' -> 'load-aware'."""
    if not isinstance(config_file, str) or not config_file:
        return None
    base = config_file.rsplit("/", 1)[-1]
    base = re.sub(r"\.ya?ml$", "", base)
    return "default" if base == "default-plugins" else base


# ---------------------------------------------------------------- explain

def _clamp(x):
    return max(0.0, min(1.0, x))


def explain(d, config):
    """Turn one decision plus the router's config into the table the Scores view draws."""
    before = list(d.get("candidates_before") or [])
    totals = d.get("totals")
    if not before:
        before = sorted(set(totals or {}) | {p for s in d.get("scores", {}).values() for p in s})
    after = d.get("candidates_after")
    if after is None:
        after = list(totals) if totals else before
    kept = set(after)

    refs = None
    if config:
        prof = d.get("profile")
        profs = config.get("profiles") or {}
        refs = profs.get(prof) if prof in profs else (profs.get("default") if "default" in profs else None)
        if refs is None and len(profs) == 1:
            refs = next(iter(profs.values()))
    wmap = {r["ref"]: r["weight"] for r in refs} if refs is not None else {}

    scorers = []
    for name in d.get("scores", {}):
        scorers.append({"name": name, "type": d.get("scorer_types", {}).get(name, name),
                        "weight": wmap.get(name) if refs is not None else None})

    rows = []
    for pod in before:
        k = pod in kept
        cells, parts = {}, []
        for s in scorers:
            raw = d["scores"][s["name"]].get(pod) if k else None
            w = s["weight"]
            clamped = _clamp(raw) if raw is not None else None
            weighted = clamped * w if (clamped is not None and w is not None) else None
            cells[s["name"]] = {"raw": raw, "clamped": clamped, "weight": w, "weighted": weighted}
            parts.append(weighted)
        calc = sum(parts) if (k and scorers and all(p is not None for p in parts)) else None
        rows.append({"pod": pod, "kept": k, "cells": cells,
                     "total_logged": (totals or {}).get(pod) if k else None,
                     "total_calc": calc, "chosen": pod == d.get("chosen"),
                     "in_flight_tokens": d.get("in_flight_tokens", {}).get(pod)})

    if not scorers:
        check = "no_scorers"
    elif refs is None or any(s["weight"] is None for s in scorers):
        check = "unknown"
    else:
        live = [r for r in rows if r["kept"] and r["total_logged"] is not None]
        if any(r["total_calc"] is None for r in live) or not live:
            check = "incomplete"
        elif all(abs(r["total_calc"] - r["total_logged"]) <= EPS for r in live):
            check = "match"
        else:
            check = "mismatch"

    tie = None
    if totals:
        cand = {p: t for p, t in totals.items() if p in kept}
        if cand:
            top = max(cand.values())
            tied = [p for p, t in cand.items() if abs(t - top) <= EPS]
            if len(tied) > 1:
                pk = d.get("picker")
                tie = {"tied": tied, "picker": pk, "rotates": pk == "max-score-picker"}
    return {"rows": rows, "scorers": scorers, "check": check, "tie": tie, "chosen": d.get("chosen"),
            "picker": d.get("picker"), "filters": d.get("filters", []), "before": before,
            "after": [p for p in before if p in kept], "filtered_out": [p for p in before if p not in kept]}
