#!/usr/bin/env python3
"""Read vllm:num_requests_waiting from every model server once per second and print "<epoch> <sum>". Runs inside the loadclient pod.
IPS = space-separated pod IPs, LIMIT = seconds to run."""
import http.client, os, time

ips = os.environ["IPS"].split()
end = time.time() + int(os.environ.get("LIMIT", "40"))
while time.time() < end:
    t, total = time.time(), 0
    for ip in ips:
        try:
            c = http.client.HTTPConnection(ip, 8000, timeout=2)
            c.request("GET", "/metrics")
            for line in c.getresponse().read().decode().splitlines():
                if line.startswith("vllm:num_requests_waiting"):
                    total += int(float(line.rsplit(" ", 1)[1]))
            c.close()
        except Exception:  # noqa: BLE001 - a poller reports what it can
            pass
    print(f"{int(t)} {total}", flush=True)
    time.sleep(max(0, 1 - (time.time() - t)))
