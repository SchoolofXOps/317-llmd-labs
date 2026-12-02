# M4 worksheet: read the llm-d router like an operator

Work from the two files you rendered in the lab: `standalone.yaml` and `gateway.yaml`.
Replace every `____` with what the YAML says. In the Evidence column write the YAML key or
the line number where you found it. Do not guess: if you cannot point at a line, you have
not found it yet.

Your answers are for you. The lab page has an answer key to open when you finish.

---

## Part A. The request path in Standalone mode

A client calls the router. Follow the request through `standalone.yaml`.

| # | Hop | Fill in | Evidence |
|---|-----|---------|----------|
| 1 | The client connects to the Service named | `____` on port `____` | |
| 2 | That port reaches the container named | `____` (the proxy), container port `____` | |
| 3 | Inside the proxy, the HTTP filter that calls the picker is named | `____` | |
| 4 | It calls the picker over gRPC at address `127.0.0.1` port | `____` (cluster name `____`) | |
| 5 | Request and response bodies are sent to the picker in this mode | `____` | |
| 6 | The picker tells the proxy its choice by setting this header | `____` | |
| 7 | The proxy sends the request to the chosen pod using a cluster of type | `____` named `____` | |
| 8 | The chosen pod listens on this port (from the pool) | `____` | |

## Part B. Gateway mode

Now open `gateway.yaml`.

1. Is there a proxy container in the rendered Deployment? `____`
2. So who plays the proxy in this mode? `____`
3. Which object connects the Gateway to the pool? Kind `____`, `backendRefs` kind `____`
4. Which field in the pool names the picker? `____`, port `____`
5. Which Service does that name resolve to? `____`
6. What does the pool say should happen when the picker is unreachable? `failureMode: ____`

## Part C. Backend discovery

1. Which object holds the label selector for the model servers? `____`
2. The selector in your render is `____`
3. Which two Kubernetes resources can the picker `watch`, according to the namespaced Roles?
   `____` and `____`
4. Which Role rule lets the picker see pods? Name the Role: `____`
5. Which file in the picker's configuration tells it where to scrape model-server load signals?
   Plugin type `____`, path `____`
6. Standalone only: a headless Service named `____` also selects the model servers. When is it used?
   `____`

## Part D. Control flow or data flow

Label each arrow with **C** (control: configuration and discovery through the Kubernetes API),
**D** (data: it carries or decides a live request) or **S** (signal: an out-of-band feed that
informs routing but is not a request).

| Arrow | Label (C, D or S) | Evidence |
|-------|-------------------|----------|
| `helm install` creates the InferencePool and HTTPRoute | `____` | |
| Gateway controller reads the HTTPRoute and InferencePool, then programs the proxy | `____` | |
| Client sends `POST /v1/chat/completions` to the proxy | `____` | |
| Proxy sends request headers and body to the picker | `____` | |
| Picker watches pods and InferencePool objects | `____` | |
| Picker scrapes `/metrics` from every model server | `____` | |
| Proxy forwards the request to the chosen pod | `____` | |
| Model server streams tokens back through the proxy to the client | `____` | |

## Part E. One sentence

Finish this sentence in your own words, using the names from your render:

"If the picker pod disappears while clients are sending requests, ______________________."

(Hint: look at `failure_mode_allow` in `standalone.yaml` and `failureMode` in both files.)
