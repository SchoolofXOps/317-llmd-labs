# OpsMate platform: pinned versions

Everything the labs install is listed here, by tag **and** digest. If a lab command and this file disagree, this file wins.
Digests below are multi-arch index digests (they resolve to the right image on arm64 and amd64) unless a row says otherwise.
Verified on 2026-11-29 (M9 rows: 2026-12-02, M10 and M11 rows: 2026-12-03, M13 row: 2026-12-05) (macOS arm64, Rancher Desktop, kind v0.33.0). See `planning/lab-tests/spike-00-stack.md` for the evidence.

## Host tools

| Tool | Version used |
|---|---|
| kind | v0.33.0 |
| kubectl | v1.37.0 |
| helm | v3.22.0 |
| jq | any 1.6+ (used by the helper scripts) |
| curl, nc | macOS defaults |

## Container images

| Component | Reference | Index digest | Platforms |
|---|---|---|---|
| kind node (Kubernetes v1.37.0) | `kindest/node:v1.37.0` | `sha256:a1ed56cfb0e7b93589bdf97c8cd566405a265939e3620fc4f5de89adff580ae5` | arm64 + amd64 |
| llm-d inference simulator | `ghcr.io/llm-d/llm-d-inference-sim:v1.2.0` | `sha256:9992453829c0dea8d120b8e0322bb0e4237cbb3c6d9ea3bdce060410c40c91c9` | amd64, arm64 |
| llm-d router endpoint picker (EPP) | `ghcr.io/llm-d/llm-d-router-endpoint-picker:v1.0.0` | `sha256:024188e998f516879f68532016ca24fabca00afbdcc2af9a61b17634e197df2c` | amd64, arm64 |
| Tokenizer ("render") service | `vllm/vllm-openai-cpu:v0.21.0` | `sha256:fc78b363009faa519a0adb5f1a287a533a922970f4463e73c00053a4aa2136e8` | amd64, arm64/v8 |
| agentgateway proxy | `cr.agentgateway.dev/agentgateway:v1.5.0` | `sha256:bf2f339ef326d32def2aaeb44b1b4549801293c19b89e764a4228667d97d9896` | includes linux/arm64 |
| agentgateway controller | `cr.agentgateway.dev/controller:v1.5.0` | `sha256:319489cb86b7f901a52a3fc532ad07f136c92756f88cf02a4040909e20001120` | includes linux/arm64 |
| Lab load client (M3 `loadclient` pod; sleeps, runs `spread.py` over `kubectl exec`) | `python:3.12-slim@sha256:5e2bdb1b0d542d5039cffb8181c65930093949194a65c365dfb1b0fe13a4fa5b` (Python 3.12.16, Debian trixie) | `sha256:5e2bdb1b0d542d5039cffb8181c65930093949194a65c365dfb1b0fe13a4fa5b` | amd64, arm64/v8 and others. Same pin as the 313 course. Used by `labs/m3/client/loadclient.yaml` |
| Envoy proxy (M5 Deep Dive only: the Standalone-mode router chart runs it next to the EPP) | `docker.io/envoyproxy/envoy:distroless-v1.33.2` (the tag the chart sets; not digest-pinned in the chart) | `sha256:85500e28ed088ec39ff0adc1be3d358a8ad062926aaa62c36b28bde00919e4e8` | amd64, arm64 (index inspected 2026-12-01) |
| llm-d routing sidecar (M8, decode pods; image name at v1.0.0 is `llm-d-router-disagg-sidecar`) | `ghcr.io/llm-d/llm-d-router-disagg-sidecar:v1.0.0` | `sha256:83cdf20199485329baca89b69d78f695735855ed93412aeaeec325d2374ced04` | amd64, arm64 (arm64 manifest `sha256:ca59f0bd799e49eda8c77f128a2473e70cbf27ce9a3b54fef0176ef5e9b25d6e`; index inspected 2026-12-02; ran on arm64 with sim v1.2.0) |
| Prometheus server (M9, namespace `monitoring`; M10 reuses it) | `quay.io/prometheus/prometheus:v3.15.0` | `sha256:efd719c99d83b060d9daefdcf00360461adf279f45ef5391f8d111892118753e` | amd64, arm64 (index inspected 2026-12-02); referenced by digest in `monitoring/prometheus-values.yaml` |
| Prometheus config reloader (sidecar of the chart's server pod) | `quay.io/prometheus-operator/prometheus-config-reloader:v0.94.1` | `sha256:06b52bd4dbe3ed6dd5905aadaf8b9987d9da4c31d37bb86deaadae68cee2d26b` | amd64, arm64; referenced by digest in `monitoring/prometheus-values.yaml` |
| KEDA operator (M9, namespace `keda`) | `ghcr.io/kedacore/keda:2.21.1` | `sha256:d09d92c0a310e3057a3c54df387b99abf2bf31352218dbe1adcb00e807886488` | amd64, arm64; referenced by digest in `autoscaling/keda-values.yaml` |
| KEDA metrics API server | `ghcr.io/kedacore/keda-metrics-apiserver:2.21.1` | `sha256:747e376b3e80dc4f72bf4f7043f47cc4cdb56f34b1aed9531789f474996e1c84` | amd64, arm64; by digest |
| KEDA admission webhooks | `ghcr.io/kedacore/keda-admission-webhooks:2.21.1` | `sha256:5f4b0b0f7831b9f53738be85e99449a1747a5effa970305fe602455ab0f4fcd3` | amd64, arm64; by digest |
| Grafana (M10, namespace `monitoring`; one Deployment in `labs/m10/grafana/grafana.yaml`, no chart) | `docker.io/grafana/grafana:12.4.16` | `sha256:982fa6bf18cc38280a30bf08c3b673486067d4805b25a9d4756688a689a993c7` | amd64, arm64, arm/v7 (index inspected 2026-12-03); referenced by tag and digest in the manifest |
| OpenTelemetry Collector (M10 Deep Dive Part 3: prints the router's spans; `labs/m10/tracing/collector.yaml`) | `docker.io/otel/opentelemetry-collector:0.165.0` | `sha256:34b24b740c3c88d3467740e8642a397c13898ef76d7295c5425164c482ed1b73` | amd64, arm64 and more (index inspected 2026-12-03; same digest as `ghcr.io/open-telemetry/opentelemetry-collector-releases/opentelemetry-collector:0.165.0`); referenced by tag and digest |
| Python client for inference-perf (M10 `perfclient` pod) | `python:3.12-slim@sha256:5e2bdb1b0d542d5039cffb8181c65930093949194a65c365dfb1b0fe13a4fa5b` | same as the M3 load client | amd64, arm64/v8. Only the memory limit differs (1 GiB), in `labs/m10/perfclient.yaml` |

Notes:
- M10: the inference-perf project's own image `quay.io/inference-perf/inference-perf` (`:v0.7.1` index `sha256:ed4a98fe7d5e183dbe8959248e26e7ea66ad45551d1aa3cb56481b1305a7e890`, and `:latest`) has **only a linux/amd64 manifest** (inspected 2026-12-03), so the lab does not use it on arm64. It installs the PyPI package instead (next table).
- The sim, EPP and render images are referenced in the manifests as `tag@digest`, so a tag move upstream cannot change what you run.
- The EPP image is set by the router chart (`tag: v1.0.0`); the chart itself is pinned by version below. It is not digest-pinned in the chart values.
- `vllm-openai-cpu:v0.21.0` is the tag the simulator's own kv-cache manifest uses at v1.2.0. The chart's built-in tokenizer sidecar default is `v0.31.0`; we do not use that sidecar. Other tags (v0.31.0 `sha256:495c84fe...`, v0.34.0 `sha256:1640fdc2...`) exist for arm64 but were not tested here.
- The render image is large (about 825 MB compressed). The first pull took 4 min 41 s on this machine.

## Helm charts

| Chart | Version | Chart digest |
|---|---|---|
| `oci://ghcr.io/llm-d/charts/llm-d-router-gateway` | v1.0.0 | `sha256:0a16af45be7457acea1d5df2a3e2b7da7583ad65efcb30a65bbd6f2fd8f6ea4e` |
| `oci://cr.agentgateway.dev/charts/agentgateway-crds` | v1.5.0 | `sha256:3a6cf44559c612ac8afb7f867aace69bbd4cdba765f1def6377b7a3186c603e3` |
| `oci://cr.agentgateway.dev/charts/agentgateway` | v1.5.0 (`--set inferenceExtension.enabled=true`) | `sha256:9216ce83965ad2ce0888014d14aac5e71333fd9d4057cd167da92b37630fbee1` |
| `oci://ghcr.io/llm-d/charts/llm-d-router-standalone` (M5 Deep Dive: release `sa`, namespace `opsmate-standalone`, values in `labs/m5/standalone/`) | v1.0.0 | `sha256:c1d1af55382ef1097188d188070385c6de02b771f34681678e658a59e975024c` |
| `oci://ghcr.io/prometheus-community/charts/prometheus` (M9: release `prometheus`, namespace `monitoring`, values `monitoring/prometheus-values.yaml`; server only) | 29.36.2 (app v3.15.0) | `sha256:26503341a6fe4a4c929ca15e65698219fd4f545dc49d7d53b0c0c3131e236653` (OCI manifest digest, checked by `monitoring/install.sh`) |
| `https://kedacore.github.io/charts` chart `keda` (M9: release `keda`, namespace `keda`, values `autoscaling/keda-values.yaml`) | 2.21.1 | file sha256 `76b45621e48e18c9872cdc0c46295e4cbac1236fd379d06bca38ef91d8fb883e` (checked by `autoscaling/install.sh`; the chart repo is not OCI, so this is the digest of the `.tgz`) |

The Standalone chart is used only in the M5 Deep Dive. The main platform uses the Gateway chart.

## Downloads that are not container images or charts (M10)

| What | Version or source | Pin | Note |
|---|---|---|---|
| inference-perf (Kubernetes SIG) | PyPI `inference-perf==0.7.1`, installed by `labs/m10/perf-run.sh install` into a venv in the `perfclient` pod | the package version only | Its dependencies (transformers 5.22.1 is pinned by the package itself; aiohttp, numpy, datasets and others are ranges) are **not** pinned, so a later install can resolve differently. About 840 MB on disk. Ran on arm64 against the simulator on 2026-12-03 |
| Tokenizer used by inference-perf on the client | Hugging Face `HuggingFaceTB/SmolLM2-135M-Instruct` (tokenizer files only, about 2 MB) | not pinned to a revision | Needed so the tool can count and cut tokens; the simulator has no real model |
| llm-d upstream dashboards (M10 Grafana) | `https://raw.githubusercontent.com/llm-d/llm-d/v1.0.0/guides/recipes/observability/grafana/dashboards/` | sha256 of each file, checked by `labs/m10/grafana/fetch-upstream.sh` | `llm-d-vllm-overview.json` `c8cf0b40...`, `llm-d-router.json` `9f846525...`, `llm-d-failure-saturation-dashboard.json` `27b3e2c5...`, `llm-d-diagnostic-drilldown-dashboard.json` `66de658d...`, `llm-d-performance-kv-cache.json` `0fedafd9...` (full values in the script) |
| GuideLLM v0.8.1 and llm-d-benchmark v1.0.0 | named in the lesson | none | Not installed or run in this course |
| KServe `LLMInferenceService` CRDs (M13 Deep Dive: schema only, release `kserve-llmisvc-crd`, namespace `kserve-crd`; the KServe controller is NOT installed) | `https://github.com/kserve/kserve/releases/download/v0.21.0/helm-chart-kserve-llmisvc-crd-v0.21.0.tgz` (API versions `serving.kserve.io` v1alpha1 and v1alpha2, storage v1alpha2) | sha256 of the `.tgz` `be27803c432cb8db70f1c9c1f72ee8f6d14eaa74393df572212b41f603db081e`, checked by `labs/m13/deep-dive/kserve-crd.sh` (inspected 2026-12-05) | Removed again by `kserve-crd.sh remove` |

## CRDs (applied with kubectl)

| What | URL | sha256 of the file on 2026-11-29 |
|---|---|---|
| Gateway API v1.6.2 (standard channel) | https://github.com/kubernetes-sigs/gateway-api/releases/download/v1.6.2/standard-install.yaml | `faede450fa178126aba41337737b97d351ebe87d93c910237ce1e072d1ca40d9` |
| Gateway API Inference Extension v1.6.2 (InferencePool `inference.networking.k8s.io/v1`) | https://github.com/kubernetes-sigs/gateway-api-inference-extension/releases/download/v1.6.2/v1-manifests.yaml | `f410dfca474608c02903087b47f1ac081706dfb6dfe7f83d00a7cc7e00c4ad0d` |
| llm-d router CRDs v1.0.0 (InferenceObjective `llm-d.ai/v1`, InferenceModelRewrite `llm-d.ai/v1alpha2`) | https://github.com/llm-d/llm-d-router/releases/download/v1.0.0/manifests.yaml | `bae0ae787ec97494ff21933882810fb49bdec88b2cf6fe14539ffeedd2ba21e3` |

`v1-manifests.yaml` of the router release contains only the InferenceObjective CRD; we apply the full `manifests.yaml`.
Server-side apply is needed for the Gateway API file (it is over 1 MB).

## Configuration conventions

| Thing | Value |
|---|---|
| kind cluster / kubectl context | `opsmate` / `kind-opsmate` |
| Namespace | `opsmate` |
| Model name (sim `--model`, render service, EPP `token-producer`, client requests) | `opsmate-chat` (must be the same everywhere, see spike report G3) |
| Helm release of the router | `opsmate` (so the pool is `opsmate`, the router Deployment is `opsmate-epp`) |
| Gateway | `inference-gateway` (class `agentgateway`), reached with `kubectl port-forward svc/inference-gateway 8080:80` |
| EndpointPickerConfig API | `llm-d.ai/v1` |
| Router built-in filter (M6, checked in the v1.0.0 source and in the router log) | `utilization-detector`, added to every scheduling profile by default: drops a pod with queue depth 5 or more, KV cache use 0.8 or more, or metrics older than 200 ms; keeps all pods if it would drop them all |
| Router scrape timing (M6 Deep Dive) | `--refresh-metrics-interval` default 50 ms (floor 50 ms); `metrics-data-source` parameter `interval` is rounded to a multiple of it; `--metrics-staleness-threshold` default 2 s is a separate setting |
| `token-load-scorer` default `queueThresholdTokens` (M6) | 4194304; score = `1 - tokens / threshold`. The Deep Dive's `token-output` policy needs router flag `allow-experimental-plugins` (chart value `router.epp.flags.allow-experimental-plugins: true`) because `outlen-bucket` is Alpha in v1.0.0 |
| Router Deployment strategy (M6) | `Recreate`, one replica: a config the router rejects at start-up means no router, and agentgateway answers 500 `ext_proc failed` until `helm rollback` |
| M6 values files and helpers | `labs/m6/` (`queue-off`, `broken-ref`, `broken-type`, `mix.sh`, `park.sh`, `explain.sh`, `decisions.sh`, `report.sh`) and `labs/m6/deep-dive/` (`queue-only`, `token-prompt`, `token-output`, `token-output-noflag`, `queue-stale`); no new image |
| M8 files (prefill/decode disaggregation) | `labs/m8/`: pools in `pd/` (`prefill.yaml`, `decode.yaml`, `sidecar-trace.patch.yaml`), `sim-per-token.patch.yaml`, policies `pd`, `pd-always`, `pd-rollout` in `policies/`, helpers `run.sh`, `report.sh`, `trace.sh`, `sweep.sh`, `probe.sh`, `direct.sh`, `counters.sh`, `policy.sh`, `catch-up.sh`; the sidecar image is the only new image. It is pinned by tag and digest in `pd/decode.yaml`. The router chart's own image tag is unchanged |
| M8 role label and the rollout screener | role label `llm-d.ai/role` = `prefill` or `decode` (router v1.0.0 `decode-filter` also keeps pods WITHOUT the label). `disaggregatedset-rollout-screener` is Alpha in v1.0.0 and needs router flag `allow-experimental-plugins` (set in `policies/pd-rollout.values.yaml`) |
| M9 files (autoscaling and placement) | `labs/m9/`: router policy `autoscale` (`policies/autoscale.values.yaml`: the chart's default scoring plus `inflight-load-producer`), `scaledobject.yaml` (KEDA, trigger on `llm_d_epp_inflight_requests`, threshold 3 per replica, 3 to 6 replicas), `sim-coldstart.patch.yaml` (`--startup-duration=30s` and a readiness probe on `/health/ready`), `load.py`, helpers `burst.sh`, `latency.sh`, `share.sh`, `newpod.sh`, `cpu.sh`, `policy.sh`, `catch-up.sh`, `lib.sh`. Prometheus (`monitoring/`) and KEDA (`autoscaling/`) are installed by the scripts in `labs/opsmate-platform/` and removed by the M9 Teardown |
| M9 pinning honesty | The Prometheus and KEDA images are pinned by digest in their values files. The Prometheus chart is pulled by version and its manifest digest is checked; the KEDA chart is checked by the sha256 of the file. The python image of the load client is the M3 pin. No other image is new |
| M10 files (observability and benchmarking) | `labs/m10/`: Grafana in `grafana/` (manifest, `install.sh`, our dashboard `dashboards/opsmate-sli.json`, `fetch-upstream.sh`), `prometheus-rules.values.yaml` (recording and alert rules, applied with `PROM_EXTRA_VALUES=... bash labs/opsmate-platform/monitoring/install.sh`), load tools `load.py`, `run.sh`, `report.sh`, `views.sh`, `compare.sh`, `pods.sh`, `replicas.sh`, panel and rule helpers `panels.sh`, `families.sh`, `alerts.sh`, `alert-test.sh`, `q.sh`, `mem.sh`, optional `perfclient.yaml`, `inference-perf.yaml`, `perf-run.sh`, Deep Dive `tracing.sh`, `policies/tracing.values.yaml`, `tracing/collector.yaml`, `deep-dive/`, and `catch-up.sh` |
| M10 changes to the shared Prometheus values | `monitoring/prometheus-values.yaml` gained a `namespace` label on the router and sim jobs and a `gateway` job (agentgateway proxy, port 15020). `monitoring/install.sh` accepts `PROM_EXTRA_VALUES`. Both are additive: M9's queries and checks are unchanged |
| M10 router facts (router v1.0.0 and agentgateway v1.5.0, observed 2026-12-03) | `llm_d_epp_request_ttft_seconds` and `llm_d_epp_request_streaming_itl_seconds` fill only for streaming requests (label `streaming`). With agentgateway in front, `llm_d_epp_request_error_total{error_code="ModelServerError"}` counts every request, including answered ones, and the router's `request` span has status Error: the error ratio must come from `agentgateway_requests_total`. Tracing is `router.tracing.enabled` (chart), default sampler `parentbased_traceidratio` 0.1, exporter OTLP over gRPC. The chart hard-codes `OTEL_TRACES_EXPORTER=otlp`, and a duplicate env entry makes the Deployment patch fail |
| M11 files (multi-tenancy, flow control, agent traffic) | `labs/m11/`: objectives `objectives.yaml` (`interactive` 100, `background` -10, `llm-d.ai/v1`), router policies `policies/flow.values.yaml` and `flow-strict.values.yaml` (Deep Dive: `deep-dive/flow-holdback`, `flow-evict`, `flow-longttl`, `flow-nogate`, `flow-agent`), gateway ceiling `tenant-limit.yaml` (`AgentgatewayPolicy`), load tool `load.py` + `run.sh`, reports `report.sh` and `tenants.sh`, `compare.sh classes\|tenants\|holdback\|evict`, `ask.sh`, `burst.sh`, `policy.sh`, `catch-up.sh`. No new image, chart or download: everything runs on the router chart v1.0.0, agentgateway v1.5.0 and the M3 load client. Prometheus and Grafana are the M9 and M10 installs |
| M11 router and gateway facts (router v1.0.0, agentgateway v1.5.0, observed 2026-12-03) | Flow control is off unless the config has `featureGates: [flowControl]`; a `flowControl:` section without the gate is ignored except the saturation detector. A request is tied to an `InferenceObjective` only by the header `x-llm-d-inference-objective` (a model name or an unknown name gives priority 0). The CRD serves `v1` and `v1alpha2` and stores `v1alpha2`; the chart's own `router.inferenceObjectives` renders `v1alpha2` objects. Refusals are `429` with `x-llm-d-request-dropped-reason` (`rejected-saturated`, `rejected-ttl-expired`) and a JSON body; with the gate off a saturated pool refuses negative-priority requests with `429` and the body `system saturated, sheddable request dropped` and no reason header. The router's queue wait is NOT cut at 10 s by agentgateway v1.5.0 (waits of 37 s were answered `200`, see the Deep Dive). `enableEviction` cancels running negative-priority requests; the client then sees HTTP 500 `ext_proc failed: failed to send request`. `AgentgatewayPolicy` `traffic.rateLimit.conditional` with a CEL condition on a header gives a per-tenant local rate limit (`429`, plain text `rate limit exceeded`) |
