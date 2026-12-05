# Incident note: <<one line: what the users saw>>

Date: <<date>>        Written by: <<name>>        Status: <<resolved / monitoring>>

## Impact
<<Who was affected, what they saw, for how long. Count requests from the run file (sent, failed). Say "simulated".>>

## Timeline (one clock, the probe's)
| Time | What happened | Evidence |
|---|---|---|
| T+0 s | <<the fault>> | results/<<run>>.event |
| T+? s | <<first failed request>> | results/<<run>>.jsonl |
| T+? s | <<last failed request>> | results/<<run>>.jsonl |
| T+? s | <<the platform serves normally again>> | <<command or file>> |

## Cause
<<Name the pod, say what you proved and what you only suspect.>>

## What the platform did by itself
<<What you saw the router, the readiness probe and the Deployment do.>>

## What we change so it costs less next time
- <<a setting, a probe, a runbook line>>

## What we did not test
<<Plainly.>>
