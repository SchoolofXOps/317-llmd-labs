# Incident note: one model server was killed and 2 in-flight requests were cut (simulated traffic)

Date: 2026-12-05        Written by: the course author (reference run)        Status: resolved

## Impact
During a 120 s steady run of 334 requests (simulated model times) through the gateway, 332 were answered, 2 streams were cut and 0 returned an error. The 2 cut requests were in flight on the killed pod when it died. No request sent after the fault failed. Run file: `results/incident-1.jsonl`.

## Timeline (one clock, the probe's)
| Time | What happened | Evidence |
|---|---|---|
| T+0 s (46.2 s into the run) | The process of `sim-79786dc7cd-r692b` received SIGKILL | results/incident-1.event, incident-1.event.log |
| T-1.1 s | The 2 requests that were later cut were sent and were in flight on that pod | results/incident-1.jsonl (status 200, stream not finished) |
| T+1.6 s | The pod answered its first request again | `labs/m12/victim.sh m14-incident-1` (back_after_s 1.6) |
| after the kill | One readiness-probe failure was recorded on the pod; restart count 1 | `kubectl describe pod`, events |

## Cause
The injected kill of the model-server process. Proven: the event log names the pod and the signal, and the restart count of that pod is 1. Only suspected: that the 1.6 s is typical. It comes from one kill of one pod.

## What the platform did by itself
The kubelet restarted the container (the pod was not deleted) and one readiness-probe failure was recorded. The router was running the flow policy. No request sent after the kill failed; I did not capture which pods served them, so I do not claim how the router avoided the dead pod.

## What we change so it costs less next time
- Keep the in-flight window short: clients that retry a cut stream once would have turned 2 cut requests into 0 visible failures. Add that to the client guidance.
- Runbook line: after a model-server restart, check `bash labs/m14/status.sh` shows 3/3 before sending a burst.

## What we did not test
Real model-load time after a restart (the simulator starts in about a second), more than one pod down, a kill of the router or the gateway, and a kill during a burst.
