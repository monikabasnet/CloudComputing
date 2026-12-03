#!/usr/bin/env bash
set -euo pipefail
umask 077

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TLS_DIR="$ROOT/security/generated"

cd "$TLS_DIR"

for file in ca.crt kafka.crt kafka.key; do
  if [ ! -f "$file" ]; then
    echo "ERROR: Required certificate file missing: $file"
    exit 1
  fi
done

for file in kafka.keystore.p12 kafka.truststore.p12 kafka.credentials; do
  if [ -e "$file" ]; then
    echo "ERROR: Existing Kafka store material detected."
    echo "No existing files will be overwritten."
    exit 1
  fi
done

echo "===== GENERATING KAFKA STORE CREDENTIALS ====="

openssl rand -hex 32 > kafka.credentials

export KAFKA_STORE_PASSWORD="$(cat kafka.credentials)"

echo "Kafka store password: GENERATED"

echo "===== GENERATING KAFKA KEYSTORE ====="

openssl pkcs12 -export \
  -in kafka.crt \
  -inkey kafka.key \
  -certfile ca.crt \
  -name kafka \
  -out kafka.keystore.p12 \
  -passout env:KAFKA_STORE_PASSWORD

echo "Kafka PKCS12 keystore: CREATED"

echo "===== GENERATING KAFKA TRUSTSTORE ====="

keytool -importcert \
  -alias ca4-ca \
  -file ca.crt \
  -keystore kafka.truststore.p12 \
  -storetype PKCS12 \
  -storepass:env KAFKA_STORE_PASSWORD \
  -noprompt

chmod 600 \
  kafka.keystore.p12 \
  kafka.truststore.p12 \
  kafka.credentials

unset KAFKA_STORE_PASSWORD

echo "Kafka PKCS12 truststore: CREATED"
echo "Store file permissions: 600"
echo "===== KAFKA STORE GENERATION COMPLETE ====="
