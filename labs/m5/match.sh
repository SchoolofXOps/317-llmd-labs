#!/usr/bin/env bash
# Prove that the pod the EPP chose is the pod that answered.
#   bash labs/m5/match.sh [N]       (default 8 requests, each with its own prompt and request id)
# For every request it compares the X-Inference-Pod header with the pod named in the EPP log.
N="${1:-8}"; RUN="m5-match-$RANDOM"; OK=0
for i in $(seq 1 "${N}"); do
  ID="${RUN}-${i}"
  HDR=$(bash "$(dirname "$0")/ask.sh" "${ID}" "Question ${RUN} number ${i}: name a colour." | awk '/^X-Inference-Pod/{print $2}')
  EPP=""
  [ -n "${HDR}" ] && EPP=$(bash "$(dirname "$0")/trace.sh" "${ID}" | awk '/^EPP chose/{print $3}')
  if [ -n "${HDR}" ] && [ "${HDR}" = "${EPP}" ]; then OK=$((OK+1)); fi
  printf '%-18s header=%s  epp=%s\n' "${ID}" "${HDR:--}" "${EPP:--}"
done
echo "match: ${OK}/${N}"
