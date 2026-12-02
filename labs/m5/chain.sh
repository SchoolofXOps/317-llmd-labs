#!/usr/bin/env bash
# Read the whole object chain, top to bottom, in the order you should check it.
#   bash labs/m5/chain.sh
# Read-only. It prints what each object REPORTS, then what is really there.
CTX=kind-opsmate; NS=opsmate
k() { kubectl --context "${CTX}" -n "${NS}" "$@"; }
# Gateway keeps its conditions in .status.conditions; HTTPRoute and InferencePool keep one list per parent.
gcond() { jq -r --arg who "$1" '.status.conditions[]? | "   \($who) \(.type)=\(.status) (\(.reason))"'; }
pcond() { jq -r --arg who "$1" '.status.parents[]?.conditions[]? | "   \($who) \(.type)=\(.status) (\(.reason))"'; }

echo "== 1 Gateway"
k get gateway inference-gateway -o json 2>/dev/null | gcond "gateway/inference-gateway" || echo "   gateway/inference-gateway: NOT FOUND"
echo "== 2 HTTPRoute"
if k get httproute opsmate >/dev/null 2>&1; then
  k get httproute opsmate -o json | pcond "httproute/opsmate"
  echo "   backend: $(k get httproute opsmate -o json | jq -r '.spec.rules[].backendRefs[] | "\(.kind)/\(.name)"' | paste -sd, -)"
else
  echo "   httproute/opsmate: NOT FOUND"
fi
echo "== 3 InferencePool"
if k get inferencepool opsmate >/dev/null 2>&1; then
  k get inferencepool opsmate -o json | pcond "inferencepool/opsmate"
  SEL=$(k get inferencepool opsmate -o json | jq -r '.spec.selector.matchLabels | to_entries | map("\(.key)=\(.value)") | join(",")')
  echo "   selector: ${SEL}   pods matching: $(k get pods -l "${SEL}" --no-headers 2>/dev/null | wc -l | tr -d ' ')"
else
  echo "   inferencepool/opsmate: NOT FOUND"
fi
echo "== 4 EPP"
echo "   deployment ready: $(k get deploy opsmate-epp -o jsonpath='{.status.readyReplicas}/{.spec.replicas}' 2>/dev/null)   ready endpoints behind Service: $(k get endpointslices -l kubernetes.io/service-name=opsmate-epp -o json | jq '[.items[].endpoints[]? | select(.conditions.ready == true)] | length')"
