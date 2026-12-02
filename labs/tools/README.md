# labs/tools/ — live tooling

| Tool | Start | What it is |
|---|---|---|
| [`router-xray/`](router-xray/README.md) | `bash labs/tools/router-xray/start.sh` | A local, read-only page that shows your own cluster: which pod got each request (M5) and the scores behind one routing decision (M6). One tool; each later module adds a view to it. |

The tools read your real lab environment and draw it in the same visual language as the course simulators (see `../../SIM-TOOLKIT.md`). The simulators teach the model; these show what your cluster actually did.

`run-checks.mjs` is the checker behind `bash labs/verify`.
