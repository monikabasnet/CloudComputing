#!/usr/bin/env bash
set -euo pipefail
umask 077

source "$(dirname "$0")/common.sh"

OUT="$ROOT/security/generated"

if [ -e "$OUT" ]; then
    echo "STOP: Existing TLS material found."
    exit 1
fi

mkdir -p "$OUT"

openssl req -x509 -newkey rsa:3072 \
  -sha256 -days 365 -nodes \
  -subj "/CN=CA4 Development CA" \
  -keyout "$OUT/ca.key" \
  -out "$OUT/ca.crt" \
  >/dev/null 2>&1

for svc in kafka mongodb; do

    if [ "$svc" = kafka ]; then
        SAN="DNS:kafka,DNS:kafka-0.kafka.${APP_NAMESPACE}.svc.cluster.local,IP:${VPN_CLOUD_IP}"
    else
        SAN="DNS:mongodb,DNS:mongodb.${APP_NAMESPACE}.svc.cluster.local,DNS:mongodb-0.mongodb.${APP_NAMESPACE}.svc.cluster.local,DNS:localhost,IP:127.0.0.1"
    fi

    cat > "$OUT/$svc.cnf" <<CONF
[req]
distinguished_name = dn
prompt = no
[dn]
CN = $svc
[v3_req]
basicConstraints = CA:FALSE
keyUsage = digitalSignature,keyEncipherment
extendedKeyUsage = serverAuth,clientAuth
subjectAltName = $SAN
CONF

    openssl req -new -newkey rsa:3072 -nodes \
      -config "$OUT/$svc.cnf" \
      -keyout "$OUT/$svc.key" \
      -out "$OUT/$svc.csr" \
      >/dev/null 2>&1

    openssl x509 -req \
      -in "$OUT/$svc.csr" \
      -CA "$OUT/ca.crt" \
      -CAkey "$OUT/ca.key" \
      -CAcreateserial \
      -days 365 -sha256 \
      -extfile "$OUT/$svc.cnf" \
      -extensions v3_req \
      -out "$OUT/$svc.crt" \
      >/dev/null 2>&1

    openssl verify \
      -CAfile "$OUT/ca.crt" \
      "$OUT/$svc.crt"
done

python3 - "$OUT" <<'PY'
import secrets
import sys
from pathlib import Path

out = Path(sys.argv[1])

for name in (
    "keystore-password.txt",
    "truststore-password.txt",
    "mongo-password.txt",
    "mongo-app-password.txt",
):
    (out / name).write_text(secrets.token_urlsafe(32))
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

echo "===== KAFKA VPN CERTIFICATE ====="

openssl x509 -in "$OUT/kafka.crt" \
  -noout -ext subjectAltName

echo "===== MONGODB CERTIFICATE ====="

openssl x509 -in "$OUT/mongodb.crt" \
  -noout -ext subjectAltName

echo "===== TLS GENERATION: PASS ====="
