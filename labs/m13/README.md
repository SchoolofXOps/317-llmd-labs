# labs/m13: security, GitOps and KServe

| Path | What it is |
|---|---|
| `platform/` | The platform's own files for this module, as one tree: `networkpolicy.yaml` (who may reach the model servers and the router), `rbac.yaml` (the read-only `oncall` account), `gateway.yaml` (the gateway with an HTTPS listener) and `kustomization.yaml`, which also pulls in the model-server manifests from `labs/opsmate-platform/base/`. |
| `render.sh` | Renders the whole platform into `results/platform.yaml` without touching the cluster (`kubectl kustomize` plus `helm template` of the pinned router chart), then lists the objects and checks every image for a digest. |
| `rbac-audit.sh` | One row per service account, one column per question (`kubectl auth can-i --as`). |
| `reach.sh <pod> <sim\|gateway>` | One connection from a pod to the model-server Service or the gateway, with a header row. A timeout and an HTTP answer are different results. |
| `lookalike.yaml` | A pod that carries the gateway's label, to show that a NetworkPolicy trusts labels. Removed in the Teardown. |
| `tls/make-cert.sh`, `tls/openssl.cnf`, `tls/curl-https.sh` | Make a self-signed certificate and load it into the Secret `opsmate-gateway-tls` (the key never stays on disk); one HTTPS request through a temporary port-forward, `trusted` or `untrusted`. |
| `portforward.sh` | One request to a model server through `kubectl port-forward` (optional section). |
| `catch-up.sh` | Rebuilds what the Deep Dive needs on top of the M6 end state (platform on the default policy, client pod). |
| `deep-dive/` | Files for the Deep Dive: a sample `LLMInferenceService`, a second tenant's route. |
| `results/` | YOUR output: the public certificate and the render. Written by you, kept after the Teardown, never published. |
| `checks.json` | The core path of the lab (Steps 1 to 7). Run with `bash labs/verify m13`. |
| `optional.checks.json` | The optional sections (certificate rotation, port-forward, drift). Run with `bash labs/verify m13 optional`; a check for a section you skipped fails. |
| `teardown.checks.json`, `deep-dive.checks.json` | Run with `bash labs/verify m13 [teardown\|deep-dive]`. |

Run everything from the repository root. NetworkPolicy is enforced by kind's default network layer (`kindnet`) at the pinned versions; the certificate is self-signed for the lab. All latency figures are SIMULATED. Pins: see `labs/opsmate-platform/PINS.md`.
