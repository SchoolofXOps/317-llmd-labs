#!/usr/bin/env bash
# What can each service account in the namespace do? Prints one row per account, one column per question.
# Uses `kubectl auth can-i --as`, so it needs permission to impersonate (a kind admin has it).
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"; . "${HERE}/lib.sh"
q() { k auth can-i "$2" "$3" --as "system:serviceaccount:${NS}:$1" ${4:+-n "$4"} 2>/dev/null | head -n 1; }
printf '%-18s %-10s %-12s %-13s %-12s %-13s\n' ACCOUNT LIST_PODS READ_SECRETS EXEC_IN_POD DELETE_PODS PODS_KUBESYS
for sa in opsmate-epp inference-gateway default oncall; do
  printf '%-18s %-10s %-12s %-13s %-12s %-13s\n' "${sa}" \
    "$(q "${sa}" list pods)" "$(q "${sa}" get secrets)" "$(q "${sa}" create pods/exec)" "$(q "${sa}" delete pods)" "$(q "${sa}" list pods kube-system)"
done
