#!/usr/bin/env bash
# List the metric families Prometheus holds for one scrape job, with the number of series in each. A family is a metric name
# without the _bucket, _sum and _count suffixes of a histogram.
#   bash labs/m10/families.sh opsmate-epp      the router          (llm_d_epp_*)
#   bash labs/m10/families.sh sim              the model servers   (vllm:*)
#   bash labs/m10/families.sh gateway          the gateway proxy   (agentgateway_*)
#   bash labs/m10/families.sh opsmate-epp request     only the router families with "request" in the name
# Only families that start with the prefix of interest are shown (go_*, process_* and the like are left out).
set -euo pipefail
JOB="${1:?usage: bash labs/m10/families.sh opsmate-epp|sim|gateway [word]}"; WORD="${2:-}"   # word: show only the families whose name contains it
case "${JOB}" in opsmate-epp) P='llm_d_epp_';; sim) P='vllm:';; gateway) P='agentgateway_(requests|request_|upstream_)';; *) echo "unknown job" >&2; exit 2;; esac
kubectl --context kind-opsmate get --raw "/api/v1/namespaces/monitoring/services/prometheus-server:80/proxy/api/v1/query?query=$(printf %s "count by (__name__) ({job=\"${JOB}\"})" | jq -sRr @uri)" \
  | jq -r --arg p "^(${P})" '[.data.result[] | {n: (.metric.__name__ | sub("_(bucket|sum|count)$"; "")), c: (.value[1] | tonumber)}
      | select(.n | test($p))] | group_by(.n) | map({n: .[0].n, series: (map(.c) | add)}) | sort_by(.n)[] | "\(.series)\t\(.n)"' \
  | awk -F'\t' -v w="${WORD}" 'BEGIN {printf "%6s  %s\n", "series", "family"} w == "" || index($2, w) {printf "%6s  %s\n", $1, $2}'
