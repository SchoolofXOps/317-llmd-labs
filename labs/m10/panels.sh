#!/usr/bin/env bash
# Ask Grafana which panels of a dashboard have data. It reads the dashboard through Grafana's HTTP API, runs every panel query
# against Prometheus through Grafana's data source proxy over the last 15 minutes, and prints one line per panel:
#   data   <series>  <title>      the panel would draw something
#   BLANK  0         <title>      no series came back
# Dashboard variables are replaced by "match everything"; $__rate_interval becomes 1m. Needs traffic in the last 15 minutes.
#   bash labs/m10/panels.sh opsmate-sli
#   bash labs/m10/panels.sh 'vLLM Overview'
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
UID_="${1:?usage: bash labs/m10/panels.sh <dashboard-uid>}"; PORT="${GRAFANA_PORT:-13000}"; AUTH="admin:opsmate-lab"
kubectl --context "${CTX}" -n monitoring port-forward svc/grafana "${PORT}:3000" >/dev/null 2>&1 &
echo $! >> "${PIDFILE}"; disown
for _ in $(seq 1 30); do curl -fsS -m 2 "http://127.0.0.1:${PORT}/api/health" >/dev/null 2>&1 && break; sleep 1; done
# The argument can be a dashboard uid or any part of its title (the upstream vLLM overview ships without a uid).
UID_="$(curl -fsS -m 20 -u "${AUTH}" "http://127.0.0.1:${PORT}/api/search?type=dash-db" | jq -r --arg a "${UID_}" '[.[] | select(.uid == $a or (.title | ascii_downcase | contains($a | ascii_downcase)))][0].uid // empty')"
[ -n "${UID_}" ] || { echo "no dashboard matches '${1}'" >&2; exit 1; }
DASH="$(curl -fsS -m 20 -u "${AUTH}" "http://127.0.0.1:${PORT}/api/dashboards/uid/${UID_}")"
echo "dashboard: $(jq -r '.dashboard.title' <<<"${DASH}")"
printf '%-6s %-4s %s\n' state n panel
END=$(date +%s); START=$((END - 900))
DATA=0; BLANK=0
while IFS= read -r panel; do
  title="$(jq -r '.title' <<<"${panel}")"; exprs="$(jq -c '.exprs' <<<"${panel}")"
  N=0
  while IFS= read -r expr; do
    [ -n "${expr}" ] || continue
    EXPR="$(sed -E 's/\$\{?__rate_interval\}?/1m/g; s/\$\{?__interval\}?/1m/g; s/\$\{?__range\}?/15m/g; s/\$\{?[A-Za-z_][A-Za-z0-9_]*\}?/.*/g' <<<"${expr}")"
    C="$(curl -fsS -m 30 -u "${AUTH}" -G "http://127.0.0.1:${PORT}/api/datasources/proxy/uid/prometheus/api/v1/query_range" \
        --data-urlencode "query=${EXPR}" --data-urlencode "start=${START}" --data-urlencode "end=${END}" --data-urlencode "step=15" 2>/dev/null \
        | jq '[.data.result[]? | select(.values | length > 0)] | length' 2>/dev/null || echo 0)"
    N=$((N + C))
  done < <(jq -r '.[]' <<<"${exprs}")
  if [ "${N}" -gt 0 ]; then printf 'data   %-4s %s\n' "${N}" "${title}"; DATA=$((DATA + 1)); else printf 'BLANK  %-4s %s\n' 0 "${title}"; BLANK=$((BLANK + 1)); fi
done < <(jq -c '[.dashboard.panels[] | (if .panels then .panels[] else . end) | select(.type != "row" and .type != "text" and (.targets // [] | length) > 0)]
                | .[] | {title: .title, exprs: [.targets[] | .expr // empty]}' <<<"${DASH}")
echo "panels with data: ${DATA}   blank: ${BLANK}"
