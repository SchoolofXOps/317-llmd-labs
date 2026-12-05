# Incident note: <one line: what the users saw>

Date: <date>        Written by: <name>        Status: <resolved / monitoring>

## Impact
<Who was affected, what they saw (status codes, hung streams), and for how long. Count requests from the probe, do not estimate.>

## Timeline (one clock, the probe's)
| Time | What happened | Evidence (file or command) |
|---|---|---|
| T+0 s | <the event> | results/<run>.event |
| T+? s | <first failed request> | results/<run>.jsonl |
| T+? s | <last failed request> | results/<run>.jsonl |
| T+? s | <the fix> | <command> |

## Cause
<One or two sentences. Say what you proved and what you only suspect.>

## What the platform did by itself
<The router's filter, readiness, the Deployment controller. Name what you saw, not what you assume.>

## What fixed it, and how long it took
<The command, and the time from the first failed request to the last.>

## What we change so it costs less next time
- <a setting, a probe, a rollout strategy, a runbook line>

## What we did not test
<Be plain about what this note does not prove.>
