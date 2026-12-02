#!/usr/bin/env bash
# Ask the tokenizer service how it cuts a text into tokens, and how many 16-token blocks that makes.
#   bash labs/m7/render.sh "some text"          (a plain completion prompt)
#   bash labs/m7/render.sh --chat "some text"   (the same text as one chat message: the model's chat template adds tokens)
# Runs inside the loadclient pod (the tokenizer service has no port outside the cluster). Read-only.
set -euo pipefail
MODE=prompt; [ "${1:-}" = "--chat" ] && { MODE=chat; shift; }
TEXT="${1:?usage: bash labs/m7/render.sh [--chat] \"text\"}"
kubectl --context kind-opsmate -n opsmate exec -i loadclient -- python - "${MODE}" "${TEXT}" <<'PY'
import json, sys, urllib.request
mode, text = sys.argv[1], sys.argv[2]
if mode == "chat":
    path, body = "/v1/chat/completions/render", {"model": "opsmate-chat", "messages": [{"role": "user", "content": text}]}
else:
    path, body = "/v1/completions/render", {"model": "opsmate-chat", "prompt": text}
r = urllib.request.urlopen(urllib.request.Request("http://vllm-render:8082" + path, json.dumps(body).encode(), {"content-type": "application/json"}))
d = json.loads(r.read())
d = d[0] if isinstance(d, list) else d
ids = d["token_ids"]
print(f"endpoint:  {path}")
print(f"tokens:    {len(ids)}")
print(f"token ids: {ids[:12]}{' ...' if len(ids) > 12 else ''}")
print(f"blocks:    {len(ids) // 16} full block(s) of 16 tokens + {len(ids) % 16} token(s) left over (the router hashes full blocks only)")
PY
