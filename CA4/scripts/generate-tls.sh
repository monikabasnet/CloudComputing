#!/usr/bin/env bash
set -euo pipefail
umask 077

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$ROOT/scripts/load-config.sh"

TLS_DIR="$ROOT/security/generated"

mkdir -p "$TLS_DIR"
chmod 700 "$TLS_DIR"

if [ -n "$(ls -A "$TLS_DIR")" ]; then
  echo "ERROR: TLS directory is not empty."
  echo "Existing certificates will not be overwritten."
  exit 1
fi

cd "$TLS_DIR"

echo "===== GENERATING CA4 CERTIFICATE AUTHORITY ====="

openssl genrsa -out ca.key 3072

openssl req -new -x509 \
  -key ca.key \
  -sha256 \
  -days 365 \
  -subj "/CN=CA4-Threat-Monitor-CA" \
  -addext "basicConstraints=critical,CA:TRUE" \
  -addext "keyUsage=critical,keyCertSign,cRLSign" \
  -out ca.crt

echo "===== GENERATING KAFKA CERTIFICATE ====="

openssl genrsa -out kafka.key 2048

openssl req -new \
  -key kafka.key \
  -subj "/CN=kafka" \
  -out kafka.csr

cat > kafka.ext <<EXT
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature,keyEncipherment
extendedKeyUsage=serverAuth,clientAuth
subjectAltName=DNS:kafka,DNS:${KAFKA_EDGE_HOST}
EXT

openssl x509 -req \
  -in kafka.csr \
  -CA ca.crt \
  -CAkey ca.key \
  -CAcreateserial \
  -out kafka.crt \
  -days 90 \
  -sha256 \
  -extfile kafka.ext

echo "===== GENERATING MONGODB CERTIFICATE ====="

openssl genrsa -out mongodb.key 2048

openssl req -new \
  -key mongodb.key \
  -subj "/CN=${MONGODB_HOST}" \
  -out mongodb.csr

cat > mongodb.ext <<EXT
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature,keyEncipherment
extendedKeyUsage=serverAuth
subjectAltName=DNS:${MONGODB_HOST}
EXT

openssl x509 -req \
  -in mongodb.csr \
  -CA ca.crt \
  -CAkey ca.key \
  -CAserial ca.srl \
  -out mongodb.crt \
  -days 90 \
  -sha256 \
  -extfile mongodb.ext

# MongoDB requires a combined certificate and key.
cat mongodb.crt mongodb.key > mongodb.pem

chmod 600 ca.key kafka.key mongodb.key mongodb.pem
chmod 644 ca.crt kafka.crt mongodb.crt

echo "===== TLS CERTIFICATE GENERATION COMPLETE ====="
