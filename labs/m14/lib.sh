# Helpers for the M14 scripts. Every kubectl call names the context.
CTX=kind-opsmate; NS=opsmate
k() { kubectl --context "${CTX}" -n "${NS}" "$@"; }
