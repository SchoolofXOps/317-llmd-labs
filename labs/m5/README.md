# labs/m5: inference gateway and Endpoint Picker

| Path | What it is |
|---|---|
| `chain.sh` | Reads Gateway, HTTPRoute, InferencePool conditions and the real counts behind them. Read-only. |
| `ask.sh <id> [prompt]` | Sends one chat request through the gateway and prints status, `X-Inference-Pod` and body. |
| `trace.sh <id>` | Reads the EPP log for one request ID: candidates, weighted scores, chosen pod, error. |
| `match.sh [N]` | Sends N requests and compares the header pod with the EPP's chosen pod. |
| `standalone/` | Deep Dive only: simulator manifest, Standalone router values, probe and match scripts. |
| `checks.json`, `teardown.checks.json`, `deep-dive.checks.json` | Run with `bash labs/verify m5 [teardown\|deep-dive]`. |
