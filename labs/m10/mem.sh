#!/usr/bin/env bash
# Memory the node uses right now, from the container runtime inside the kind node (crictl), summed per namespace, and the
# figure Docker reports for the whole node container (it includes page cache, so it is larger).
#   bash labs/m10/mem.sh
# "working set" is the memory a container cannot give back without being killed. The unit is MiB.
set -euo pipefail
docker exec opsmate-control-plane crictl stats -o json 2>/dev/null | jq -r '
  [.stats[] | {ns: (.attributes.labels["io.kubernetes.pod.namespace"] // "?"), ws: ((.memory.workingSetBytes.value // 0) | tonumber)}]
  | (map(.ws) | add / 1048576 | floor) as $t
  | "all containers   \($t) MiB",
    (group_by(.ns) | map({ns: .[0].ns, mib: (map(.ws) | add / 1048576 | floor)}) | sort_by(-.mib) | .[] | "  \(.ns)  \(.mib) MiB")'
docker stats --no-stream --format 'node container (docker stats)   {{.MemUsage}}' opsmate-control-plane
