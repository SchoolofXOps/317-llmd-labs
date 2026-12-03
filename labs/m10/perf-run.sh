#!/usr/bin/env bash
# The upstream load tool inference-perf (kubernetes-sigs, v0.7.1) in its own pod. Optional lab step.
#   bash labs/m10/perf-run.sh install    pip install inference-perf==0.7.1 into the perfclient pod (about 840 MB; minutes)
#   bash labs/m10/perf-run.sh run        run labs/m10/inference-perf.yaml against the gateway (about a minute)
#   bash labs/m10/perf-run.sh show       copy the summary to results/inference-perf-summary.json and print the key figures
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
p() { kubectl --context kind-opsmate -n opsmate exec "$@"; }
case "${1:-}" in
  install)
    p perfclient -- sh -c 'rm -f /tmp/pip.done; nohup sh -c "python -m venv /tmp/ip && /tmp/ip/bin/pip install -q --default-timeout 90 --retries 10 inference-perf==0.7.1 > /tmp/pip.log 2>&1; echo \$? > /tmp/pip.done" >/dev/null 2>&1 &'
    echo "installing inference-perf==0.7.1 in the pod (this can take several minutes)..."
    until p perfclient -- test -f /tmp/pip.done 2>/dev/null; do sleep 5; done
    [ "$(p perfclient -- cat /tmp/pip.done)" = 0 ] && echo "installed: $(p perfclient -- /tmp/ip/bin/pip list 2>/dev/null | grep -i '^inference-perf')" || { p perfclient -- tail -5 /tmp/pip.log; exit 1; };;
  run)
    p -i perfclient -- sh -c 'rm -rf /tmp/ipw && mkdir -p /tmp/ipw && cat > /tmp/ipw/config.yaml' < "${HERE}/inference-perf.yaml"
    p perfclient -- sh -c 'cd /tmp/ipw && /tmp/ip/bin/inference-perf --config_file config.yaml > run.log 2>&1; echo "inference-perf exit code: $?"';;
  show)
    mkdir -p "${HERE}/results"
    p perfclient -- sh -c 'cat /tmp/ipw/reports-*/summary_lifecycle_metrics.json' > "${HERE}/results/inference-perf-summary.json"
    jq -r '"requests answered           \(.successes.count)",
           "schedule delay p95 (ms)     \(.load_summary.schedule_delay.p95 * 1000 | round)",
           "first token median (ms)     \(.successes.latency.time_to_first_token.median * 1000 | round)",
           "first token p95 (ms)        \(.successes.latency.time_to_first_token.p95 * 1000 | round)",
           "time per output token (ms)  \(.successes.latency.time_per_output_token.median * 1000 | round)",
           "request latency median (s)  \(.successes.latency.request_latency.median * 100 | round / 100)",
           "request latency p95 (s)     \(.successes.latency.request_latency.p95 * 100 | round / 100)",
           "output tokens per second    \(.successes.throughput.output_tokens_per_sec | round)",
           "token count mismatches      \(.successes.token_count_mismatches)"' "${HERE}/results/inference-perf-summary.json";;
  *) echo "usage: bash labs/m10/perf-run.sh install|run|show" >&2; exit 2;;
esac
