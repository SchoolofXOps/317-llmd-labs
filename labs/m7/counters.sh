#!/usr/bin/env bash
# Print the router's KV-index counters (they restart at 0 whenever the router pod restarts) and the number of pod subscribers it holds.
#   bash labs/m7/counters.sh
# Read-only. Needs the router flag metrics-endpoint-auth=false (the lab's values set it).
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
MP=$(fwd svc/opsmate-epp 9090)
curl -s "http://127.0.0.1:${MP}/metrics" | awk '/^llm_d_epp_kv_cache_index_(admissions|evictions|lookup_requests|lookup_hits)_total/{sub("llm_d_epp_kv_cache_index_","",$1); printf "%-22s %s\n",$1,$2} /^llm_d_epp_kv_cache_events_active_subscribers/{printf "%-22s %s\n","active_subscribers",$2}'
