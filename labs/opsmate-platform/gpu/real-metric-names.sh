#!/usr/bin/env bash
# Print the distinct vllm:* metric family names a server exposes, one per line, sorted.
# usage: curl -s localhost:18000/metrics | ./real-metric-names.sh > real-names.txt
grep -o '^vllm:[a-z_0-9]*' | sed -E 's/_(bucket|sum|count|created)$//' | LC_ALL=C sort -u
