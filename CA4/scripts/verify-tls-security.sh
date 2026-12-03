#!/usr/bin/env bash
set -euo pipefail
umask 077

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

source "$ROOT/scripts/load-config.sh"

TEMP_DIR="$(mktemp -d)"

trap 'rm -rf "$TEMP_DIR"' EXIT

echo "===== CA4 TLS SECURITY VALIDATION ====="

echo "===== VALIDATION TIMESTAMP UTC ====="
date -u '+%Y-%m-%dT%H:%M:%SZ'

echo "===== GENERATING UNRELATED TEST CA ====="

openssl req -x509 \
  -newkey rsa:2048 \
  -nodes \
  -days 1 \
  -subj "/CN=CA4-Untrusted-Test-CA" \
  -addext "basicConstraints=critical,CA:TRUE" \
  -keyout "$TEMP_DIR/test-ca.key" \
  -out "$TEMP_DIR/test-ca.crt" \
  >/dev/null 2>&1

chmod 644 "$TEMP_DIR/test-ca.crt"

echo "Unrelated test CA: GENERATED"

docker run --rm -i \
  --user 10001:10001 \
  --cap-drop ALL \
  --security-opt no-new-privileges \
  -e KAFKA_EDGE_HOST="$KAFKA_EDGE_HOST" \
  -e KAFKA_EDGE_PORT="$KAFKA_EDGE_PORT" \
  -v "$ROOT/security/runtime/client/ca.crt:/trusted-ca.crt:ro" \
  -v "$TEMP_DIR/test-ca.crt:/untrusted-ca.crt:ro" \
  python:3.12-slim python - <<'PY'

import os
import socket
import ssl

host = os.environ["KAFKA_EDGE_HOST"]
port = int(os.environ["KAFKA_EDGE_PORT"])


def connect(cafile, hostname):
    context = ssl.create_default_context(cafile=cafile)
    context.minimum_version = ssl.TLSVersion.TLSv1_2

    with socket.create_connection((host, port), timeout=10) as sock:
        with context.wrap_socket(
            sock,
            server_hostname=hostname
        ) as tls:
            return tls.version()


print("===== POSITIVE CONTROL: VALID TLS =====")

version = connect("/trusted-ca.crt", host)

print("TLS version:", version)
print("Trusted CA and correct hostname: PASS")


print("===== NEGATIVE TEST 1: UNTRUSTED CA =====")

try:
    connect("/untrusted-ca.crt", host)

except ssl.SSLCertVerificationError as exc:
    print("Verification error:", exc.verify_message)

    if exc.verify_code not in (18, 19, 20, 21, 27):
        raise SystemExit("FAIL: Unexpected verification error")

    print("Untrusted CA connection rejected: PASS")

else:
    raise SystemExit("FAIL: Untrusted CA was accepted")


print("===== NEGATIVE TEST 2: INCORRECT HOSTNAME =====")

try:
    connect("/trusted-ca.crt", "invalid-ca4.example")

except ssl.SSLCertVerificationError as exc:
    print("Verification error:", exc.verify_message)

    if exc.verify_code != 62:
        raise SystemExit("FAIL: Expected hostname mismatch")

    print("Incorrect hostname connection rejected: PASS")

else:
    raise SystemExit("FAIL: Incorrect hostname was accepted")


print("===== POST-TEST POSITIVE CONTROL =====")

version = connect("/trusted-ca.crt", host)

print("TLS version:", version)
print("Authorized TLS connection still working: PASS")

PY

echo "===== TLS SECURITY VALIDATION: PASS ====="
