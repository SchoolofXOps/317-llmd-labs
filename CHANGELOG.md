# Changelog

All notable changes to this course are recorded here. Versions follow [Semantic Versioning](https://semver.org/).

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
