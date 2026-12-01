#!/usr/bin/env bash
set -euo pipefail

CERT_DIR="${1:-./.local-certs}"
mkdir -p "${CERT_DIR}"

if [[ ! -f "${CERT_DIR}/mesh-ca.crt" ]]; then
  openssl req -x509 -newkey rsa:4096 -sha256 -days 365 -nodes \
    -keyout "${CERT_DIR}/mesh-ca.key" \
    -out "${CERT_DIR}/mesh-ca.crt" \
    -subj "/CN=aiops-mesh-ca" 2>/dev/null
  cp "${CERT_DIR}/mesh-ca.crt" "${CERT_DIR}/net-ca.crt"
fi

chmod 600 "${CERT_DIR}"/*.key 2>/dev/null || true
echo "Generated local certs in ${CERT_DIR}"
