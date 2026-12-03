#!/usr/bin/env bash
set -euo pipefail
umask 077

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "===== CA4 DEPLOYMENT PREFLIGHT ====="

echo "===== REQUIRED LOCAL TOOLS ====="

for tool in bash python3 make terraform aws docker ssh openssl curl lsof; do

  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "ERROR: Required tool missing: $tool"
    exit 1
  fi

  echo "$tool: PASS"

done

echo "===== REQUIRED DEPLOYMENT FILES ====="

FILES=(
  config/ca4.env
  config/secrets.env
  config/cluster.local.env
  sites/cloud/compose.yaml
  sites/cloud/mongo-init.js
  sites/edge/compose.yaml
  apps/processor/processor.py
  apps/processor/Dockerfile
  apps/processor/requirements.txt
  apps/producer/producer.py
  apps/producer/Dockerfile
  apps/producer/requirements.txt
  security/runtime/kafka/kafka.keystore.p12
  security/runtime/kafka/kafka.truststore.p12
  security/runtime/kafka/kafka.credentials
  security/runtime/mongodb/mongodb.pem
  security/runtime/mongodb/ca.crt
  security/runtime/client/ca.crt
)

for file in "${FILES[@]}"; do

  if [ ! -s "$ROOT/$file" ]; then
    echo "ERROR: Missing or empty file: $file"
    exit 1
  fi

  echo "$file: PASS"

done

echo "Required deployment files: ${#FILES[@]}"

echo "===== CONFIGURATION VALIDATION ====="

source "$ROOT/scripts/load-config.sh"

: "${PROJECT_NAME:?Missing project name}"
: "${AWS_REGION:?Missing AWS region}"
: "${KAFKA_TOPIC:?Missing Kafka topic}"
: "${REST_EDGE_PORT:?Missing REST forwarding port}"
: "${PRODUCER_METRICS_PORT:?Missing metrics port}"

echo "Required configuration variables: PASS"

echo "===== LOCAL DOCKER VALIDATION ====="

docker info >/dev/null
docker compose version

echo "Local Docker runtime: PASS"

echo "===== EDGE COMPOSE VALIDATION ====="

docker compose \
  --env-file "$ROOT/config/ca4.env" \
  -f "$ROOT/sites/edge/compose.yaml" \
  config --quiet

echo "Edge Compose configuration: PASS"

echo "===== SECURITY MATERIAL VALIDATION ====="

test -s "$HOME/.ssh/ca4_ed25519"

echo "SSH private key availability: PASS"

openssl x509 \
  -in "$ROOT/security/runtime/client/ca.crt" \
  -noout -checkend 0

echo "Client CA certificate expiry check: PASS"

if find "$ROOT/security/runtime" \
  -type f -name ca.key | grep -q .; then

  echo "ERROR: CA private key found in runtime directory"
  exit 1

fi

echo "CA private key exclusion: PASS"

echo "===== PROVISIONED INFRASTRUCTURE CHECK ====="

CLOUD_IP="$(terraform -chdir="$ROOT/infra" output -raw cloud_public_ip)"
CLOUD_USER="$(terraform -chdir="$ROOT/infra" output -raw ssh_user)"

test -n "$CLOUD_IP"
test -n "$CLOUD_USER"

echo "Terraform deployment outputs: PASS"

echo "===== CLOUD CONNECTIVITY AND DOCKER ====="

ssh -i "$HOME/.ssh/ca4_ed25519" \
  -o IdentitiesOnly=yes \
  -o StrictHostKeyChecking=yes \
  -o BatchMode=yes \
  -o ConnectTimeout=15 \
  "$CLOUD_USER@$CLOUD_IP" 'bash -s' <<'REMOTE'

set -euo pipefail

echo "Cloud SSH connectivity: PASS"

sudo -n docker info >/dev/null

sudo -n docker compose version

echo "Cloud Docker runtime: PASS"

REMOTE

echo "===== CA4 DEPLOYMENT PREFLIGHT: PASS ====="
