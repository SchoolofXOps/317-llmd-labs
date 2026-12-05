# OpsMate operator report

Prepared by: <<your name>>        Date: <<date>>        Cluster: kind `opsmate`, simulated model servers

## Summary
<<Five lines at most: what you deployed, what you changed, what you measured, what failed, what you recommend. Say "simulated" wherever a result is quoted.>>

## 1. Platform
<<What is running and how you know (the status table, the pinned files you used). One paragraph.>>

## 2. Baseline
<<Policy, workload (rate, seconds, seed), number of runs, and the RANGE for first-token time and failed requests (lowest to highest across runs). Name the run files.>>

## 3. Routing change
<<What you changed (one change), the same ranges for the new case, and whether the ranges overlap. If they overlap, say that the difference is not larger than the run-to-run noise. Name the run files.>>

## 4. Traffic classes under a burst
<<Flow control off against on: what happened to interactive requests and to agent requests (answered, queued, refused), as ranges. Name the run files and the dashboard screenshot, for example results/dashboard.png.>>

## 5. Incident
<<What failed, when, how many requests were affected, how the platform recovered, and a link to your incident note (incident-note.md).>>

## 6. What the simulation supports
<<The claims these runs can carry (for example, the router keeps a family of prompts on one pod; flow control protects interactive requests). Each claim with the run file behind it. Say "simulated".>>

## 7. Production assumptions and the GPU validation plan
<<What you assume about real GPUs, real models and real traffic, and the test you would run on a GPU cluster before acting on any number above: what to measure, what result would change your mind.>>

## 8. What was not tested
<<Plainly: what these runs do not show.>>
