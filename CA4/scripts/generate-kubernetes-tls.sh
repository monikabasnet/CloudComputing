#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CONFIG="$ROOT/security/kubernetes/cert-config"
OUT="$ROOT/security/kubernetes/generated"

umask 077

for tool in openssl keytool python3; do
    command -v "$tool" >/dev/null || {
        echo "Missing tool: $tool"
        exit 1
    }
done

if [ -e "$OUT" ]; then
    echo "STOP: Generated directory already exists."
    echo "Existing certificates will not be overwritten."
    exit 1
fi

mkdir -p "$OUT"
chmod 700 "$OUT"

echo "===== GENERATING CA4 CERTIFICATE AUTHORITY ====="

openssl req -x509 -newkey rsa:3072 \
    -sha256 -days 365 -nodes \
    -subj "/CN=CA4 Kubernetes Development CA" \
    -keyout "$OUT/ca.key" \
    -out "$OUT/ca.crt" \
    >/dev/null 2>&1

for service in kafka mongodb; do
    echo "Generating $service certificate"

    openssl req -new -newkey rsa:3072 -nodes \
        -keyout "$OUT/$service.key" \
        -out "$OUT/$service.csr" \
        -config "$CONFIG/$service-san.cnf" \
        >/dev/null 2>&1

    openssl x509 -req \
        -in "$OUT/$service.csr" \
        -CA "$OUT/ca.crt" \
        -CAkey "$OUT/ca.key" \
        -CAcreateserial \
        -days 365 -sha256 \
        -out "$OUT/$service.crt" \
        -extfile "$CONFIG/$service-san.cnf" \
        -extensions v3_req \
        >/dev/null 2>&1

    openssl verify \
        -CAfile "$OUT/ca.crt" \
        "$OUT/$service.crt"
done

python3 - "$OUT" <<'PY'
import secrets
import sys
from pathlib import Path

out = Path(sys.argv[1])

for name in (
    "keystore-password.txt",
    "truststore-password.txt",
    "mongo-admin-password.txt",
    "mongo-app-password.txt",
):
    path = out / name
    path.write_text(secrets.token_urlsafe(32))
    path.chmod(0o600)
PY

cp "$OUT/keystore-password.txt" \
   "$OUT/key-password.txt"

openssl pkcs12 -export \
    -inkey "$OUT/kafka.key" \
    -in "$OUT/kafka.crt" \
    -certfile "$OUT/ca.crt" \
    -name kafka \
    -out "$OUT/kafka.keystore.p12" \
    -passout "file:$OUT/keystore-password.txt"

keytool -importcert -noprompt \
    -alias ca4-ca \
    -file "$OUT/ca.crt" \
    -keystore "$OUT/kafka.truststore.p12" \
    -storetype PKCS12 \
    -storepass:file "$OUT/truststore-password.txt"

cat "$OUT/mongodb.crt" "$OUT/mongodb.key" \
    > "$OUT/mongodb.pem"

chmod 600 "$OUT"/*

echo "===== CERTIFICATE VALIDATION ====="

openssl verify -CAfile "$OUT/ca.crt" \
    "$OUT/kafka.crt" "$OUT/mongodb.crt"

openssl x509 -in "$OUT/kafka.crt" \
    -noout -ext subjectAltName

openssl x509 -in "$OUT/mongodb.crt" \
    -noout -ext subjectAltName

echo "===== CA4 TLS GENERATION: PASS ====="
