#!/usr/bin/env bash
# Make a self-signed certificate for the gateway and store it as a Secret. For a lab: a real platform uses a certificate from your CA.
# The private key is written to a temporary folder, loaded into the Secret, and deleted. The public certificate is kept in results/ for curl.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT="$(dirname "${HERE}")/results"; mkdir -p "${OUT}"
TMP="$(mktemp -d)"; trap 'rm -rf "${TMP}"' EXIT
openssl req -x509 -newkey rsa:2048 -nodes -days 30 -keyout "${TMP}/tls.key" -out "${OUT}/gateway.crt" -config "${HERE}/openssl.cnf" 2>/dev/null
kubectl --context kind-opsmate -n opsmate create secret tls opsmate-gateway-tls --cert="${OUT}/gateway.crt" --key="${TMP}/tls.key" --dry-run=client -o yaml \
  | kubectl --context kind-opsmate -n opsmate apply -f -
