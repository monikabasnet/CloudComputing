#!/usr/bin/env bash
set -euo pipefail
umask 077

source "$(dirname "$0")/load-config.sh"

OUT="$ROOT/security/generated"

echo "===== TLS MATERIAL VALIDATION ====="

if [ ! -e "$OUT" ]; then
    bash "$ROOT/scripts/generate-tls.sh" </dev/null
else
    for file in \
        ca.crt ca.key \
        kafka.crt kafka.key \
        kafka.keystore.p12 kafka.truststore.p12 \
        mongodb.crt mongodb.key mongodb.pem \
        key-password.txt \
        keystore-password.txt \
        truststore-password.txt \
        mongo-password.txt \
        mongo-app-password.txt
    do
        if [ ! -s "$OUT/$file" ]; then
            echo "STOP: Missing TLS material: $file"
            exit 1
        fi
    done

    openssl verify -CAfile "$OUT/ca.crt" \
      "$OUT/kafka.crt" "$OUT/mongodb.crt"

    for cert in ca kafka mongodb; do
        openssl x509 \
          -in "$OUT/$cert.crt" \
          -checkend 86400 -noout

        CERT_KEY=$(openssl x509 \
          -in "$OUT/$cert.crt" -pubkey -noout)

        PRIVATE_KEY=$(openssl pkey \
          -in "$OUT/$cert.key" -pubout)

        test "$CERT_KEY" = "$PRIVATE_KEY"

        echo "$cert certificate and key: MATCH"
    done

    echo "Existing TLS material preserved"
    echo "Existing database passwords preserved"
fi

echo "===== TLS MATERIAL VALIDATION: PASS ====="
