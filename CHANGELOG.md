# Changelog

All notable changes to this course are recorded here. Versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Changed
- M3 lab, Step 7, Fault 1 is now told as before and after: `kubectl describe svc sim` while healthy, the bad
  selector patch, the same describe again (empty `Endpoints`), the failing call, the fix, then describe and the
  call once more. Output is from a real run on 2026-12-03 (`planning/lab-tests/m3.md`). The lab walkthrough
  video 07 shows the same commands.

### Added
- Lab walkthrough videos for M3 (unit `m3-lab`, 8 videos, about 28 minutes, one per lab step): the lab page
  replayed in a terminal and vim, each command typed and explained, the captured output read out, and animated
  sketches of what happens in the cluster (port-forward, queue, traffic spread, rollout, selector and labels).
  Script `video/narration/m3-lab-tts.md`, cues `video/visuals/m3-lab.json`, sketches `video/visuals/m3-lab/`.
  Made with the `lab-walkthrough-videos` skill.
- Videos for M8 (10 videos, about 32 minutes), with code cards on 15 slides. The catalog now lists 83 videos.
- Videos: real views of the lesson simulators. M7 video 05 and M8 video 06 show captures of the prefix cache
  simulator and the prefill/decode playground, with the part being named marked.
- Generated explainer videos for M1 to M6 (56 videos, about 140 minutes): narration in the author's
  replicated voice, slides animated with reveals timed to the spoken words. Source lives in `video/`
  (narration, visual cues, config, pipeline). The videos and audio are not in this repository;
  `video/catalog/` lists every delivered video with its title, order, length and words. Not yet published to learners.
- Videos: code cards on 59 slides across M1 to M6. Where the narration names a manifest, a field, a command or
  a line of output, the real lines from the labs appear beside the diagram and the named line is picked out.

- Videos for M7 (9 videos, about 29 minutes), with code cards on 13 slides. Catalog now lists 65 videos.
- Videos: every new audio take is heard back (transcribed and compared with the script) and recorded again
  when a sentence was said twice or dropped. `python3 -m pipeline.listen <unit>` runs the same check on
  delivered audio; all M1 to M7 takes pass it.

### Changed
- Videos: audio of `m4-components` video 01 recorded again, twice: first for voice drift, then because
  the new take repeated a sentence at 0:42.

### Fixed
- Videos: the code card on M2 slide 22 pointed four lines too high after the deck embed was added to the
  M2 deep dive. The catalog now records what each card showed, so a later edit is reported.

## [0.6.0] - 2026-12-03

### Added
- **M11 Multi-Tenancy, Flow Control and Agent Traffic:** lesson (with the embedded simulator), lab, 13-question quiz and deep dive. The router's flow control (priority bands, per-tenant fairness, queue TTL, shedding, eviction), `InferenceObjective` priorities and a per-tenant gateway rate limit ran on the kind cluster. Checks 23/23, deep dive 14/14, teardown 21/21.
- Measured (simulated seconds, 3 alternating runs, busy host): with flow control the interactive first-token median fell from 2.02–2.98 to 0.45–0.50; agent medians and throughput overlap. Round-robin fairness cut the light tenant's queue wait from 1.16–1.32 to 0.11–0.13.
- Lab assets in `labs/m11/`.

### Fixed
- M11 simulator: with flow control off it no longer shows a reason header the real router does not send.

### Known issues
- M11 decks are not built yet.
- Behind agentgateway v1.5.0 an evicted request reaches the client as HTTP 500, not the 429 the router docs describe.

## [0.5.1] - 2026-12-03

### Added
- M10 whiteboard decks: concept deck (63 slides) and deep-dive deck (8 slides), embedded on the M10 pages.

### Fixed
- M10 lab Step 7: the open- and closed-loop p95 figures now match the captured output and are marked as one run each.
- M10 lab Step 14: memory figures are stated as per-pod working sets.

## [0.5.0] - 2026-12-03

### Added
- **M10 Observability and Benchmarking:** lesson, lab, 13-question quiz and deep dive. Prometheus recording rules and a burn-rate alert, Grafana with the course dashboard and five upstream llm-d dashboards, open- and closed-loop load, an alternating A/B, inference-perf v0.7.1 and router tracing into an OpenTelemetry Collector all ran on the kind cluster. Checks 23/23, deep dive 12/12, teardown 20/20.
- Measured (simulated seconds, 3 runs each): a fourth replica cut first-token p95 from 1.58–1.85 to 0.95–1.21, ranges apart. Histogram estimates of the p50 were 44% high (router) and 16% low (pods) against the exact value.
- Lab assets in `labs/m10/`; Grafana and the collector pinned in `PINS.md`.

### Known issues
- Behind agentgateway v1.5.0 the router's own error counter counts every request as an error (cause not confirmed); the lab takes the error ratio from the gateway.
- inference-perf is installed from PyPI at lab time (its image is amd64 only); its dependencies are not pinned.

## [0.4.1] - 2026-12-03

### Added
- M9 whiteboard decks: concept deck (54 slides) and deep-dive deck (8 slides), embedded on the M9 pages.

### Fixed
- M9 lesson: new pods' share in their first 30 s is 9–15% (22% belongs to a later window).
- M9 deep dive: scale-up decision times are seconds after the load started, not after it was first seen.

## [0.4.0] - 2026-12-03

### Added
- **M9 Autoscaling and Workload Placement:** lesson, lab, 13-question quiz and deep dive. Prometheus, KEDA and the HPA it creates ran on the kind cluster, scaling the model servers from the router's in-flight metric. Checks 23/23, deep dive 18/18, teardown 21/21.
- Measured (simulated seconds): CPU does not track the queue; a scale-up decision takes 11–17 s and new pods are Ready 33–60 s later; latency with and without scaling overlaps on this short burst; new pods get 9–22% of answers while the prefix scorer favours warm pods.
- Lab assets in `labs/m9/`; Prometheus and KEDA pinned in `PINS.md`.

### Changed
- The draft autoscaling files under `labs/opsmate-platform/autoscaling/` moved into `labs/m9/`.

## [0.3.1] - 2026-12-02

### Added
- M8 whiteboard decks: concept deck (51 slides) and deep-dive deck (8 slides), embedded on the M8 pages.

## [0.3.0] - 2026-12-02

### Added
- **M8 Prefill/Decode Disaggregation:** lesson (with the embedded simulator), lab, 12-question quiz and deep dive. The real disaggregated path (llm-d routing sidecar v1.0.0, role-labelled pools, two router profiles) ran on the kind cluster; model, latencies and KV transfer are simulated. Checks 26/26, deep dive 23/23, teardown 14/14.
- Measured (simulated seconds): on this fleet the split costs long prompts about 0.19 s at light load and lowers throughput at heavy load; short prompts overlap. The pages state when the split does not pay.
- Lab assets in `labs/m8/`; sidecar image pinned by tag and digest.

## [0.2.1] - 2026-12-02

### Added
- M7 whiteboard decks: concept deck (46 slides) and deep-dive deck (8 slides).
- Deep-dive decks are now embedded on the Deep Dive pages of M1–M7 and M15.

### Fixed
- M7 deep dive: token count in the eviction explanation now matches the captured output.

## [0.2.0] - 2026-12-02

### Added
- **M7 Prefix Cache and Cache-Aware Routing:** lesson (with the embedded simulator), lab, 13-question quiz and deep dive. Lab validated on the kind cluster (checks 21/21, teardown 12/12, deep dive 20/20). Measured, with simulated timings: prefix policies raise the cached-token share from 56–58% to 86–88% on a 9-family mix; approximate and precise modes overlap.
- Lab assets in `labs/m7/`.

### Known issues
- `labs/opsmate-platform/policies/lib.sh` can leave a `kubectl port-forward` running; M7 uses its own fixed helper.
- `precise-prefix.values.yaml` comment says the router block size must equal the pods'; it need not.

## [0.1.0] - 2026-12-02

First public preview. About half the modules are complete.

### Added
- Course site (Docusaurus) with setup pages: prerequisites and environment for a local kind cluster.
- **M1–M6 complete:** lesson, lab, quiz, deep dive and whiteboard decks. Every lab was run on a real kind cluster (macOS arm64) and its `bash labs/verify` checks pass.
  - M1 Course Overview and Lab Setup
  - M2 LLM Inference Concepts for Platform Engineers
  - M3 GPU-Free Model Serving with llm-d-inference-sim
  - M4 llm-d Architecture
  - M5 Inference Gateway and Endpoint Picker
  - M6 Load-Aware Routing — Scorers, Pickers and Plugins
- **M15 Real-GPU Validation (optional):** written, not yet validated on GPU hardware.
- Interactive simulators for M2, M6, M7, M8, M11 and M15.
- 16 whiteboard decks, all passing the live reveal.js test (text 18 px or larger at 1280x720).
- Router X-Ray (`labs/tools/router-xray`): optional read-only live view of router picks (M5) and scores (M6).
- Lab assets in `labs/`, with machine checks (`labs/mN/checks.json`) and a pinned platform (`labs/opsmate-platform/PINS.md`).

### Not yet available
- M7–M14 are placeholder pages.
- Practice tests and assignments.

### Known issues
- M4 deep-dive deck, slide 2: implies the gateway's `failureMode` setting changes the outcome when the router is down. On agentgateway v1.5.0 it is ignored (router down returns 500 either way). Slide DD·05 and the M5 lab state the measured behaviour.
- M15 quiz has 7 questions (target 10+).
- Validated on macOS Apple Silicon only. Linux, amd64, WSL2 and Docker Desktop are untested.
