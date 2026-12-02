#!/usr/bin/env bash
# One small seeded benchmark through the gateway. Needs: kubectl port-forward svc/inference-gateway 8080:80
# Reuses the loadgen from M2 so the real run and the simulated runs are the SAME traffic pattern.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT="${1:-gpu-run}"
cd "${HERE}/../../m2"
python3 loadgen.py --url "${GATEWAY_URL:-http://localhost:8080}" --model opsmate-chat \
  --rate 2 --duration 60 --short-words 50 --long-words 1500 --long-fraction 0.1 \
  --max-tokens 64 --max-num-seqs 16 --seed 7 --out "${HERE}/${OUT}"
python3 "${HERE}/summarize.py" "${HERE}/${OUT}"
