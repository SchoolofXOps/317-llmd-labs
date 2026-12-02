# Changelog

All notable changes to this course are recorded here. Versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added
- Generated explainer videos for M1 to M6 (56 videos, about 140 minutes): narration in the author's
  replicated voice, slides animated with reveals timed to the spoken words. Source lives in `video/`
  (narration, visual cues, config, pipeline). The videos and audio are not in this repository;
  `video/catalog/` lists every delivered video with its title, order, length and words. Not yet published to learners.
- Videos: code cards on 59 slides across M1 to M6. Where the narration names a manifest, a field, a command or
  a line of output, the real lines from the labs appear beside the diagram and the named line is picked out.

### Changed
- Videos: audio of `m4-components` video 01 recorded again (voice drift in the first take).

## [0.2.0] - 2026-12-02

### Added
- **M7 Prefix Cache and Cache-Aware Routing:** lesson (with the embedded simulator), lab, 13-question quiz and deep dive. Lab validated on the kind cluster (checks 21/21, teardown 12/12, deep dive 20/20). Measured, with simulated timings: prefix policies raise the cached-token share from 56–58% to 86–88% on a 9-family mix; approximate and precise modes overlap.
- Lab assets in `labs/m7/`.

### Known issues
- M7 decks are not built yet.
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
