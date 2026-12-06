#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/load-config.sh"

echo "===== CA4 DEPLOYMENT PREFLIGHT ====="

for tool in \
    aws terraform docker kubectl k3d \
    python3 openssl keytool ssh ssh-keygen git wg
do
    if command -v "$tool" >/dev/null 2>&1; then
        echo "$tool: AVAILABLE"
    else
        echo "STOP: Missing prerequisite: $tool"
        exit 1
    fi
done

echo "===== DOCKER ENGINE ====="

docker info >/dev/null 2>&1
echo "Docker engine: READY"

echo "===== AWS AUTHENTICATION ====="

aws sts get-caller-identity >/dev/null
echo "AWS authentication: PASS"

echo "===== SSH KEY AVAILABILITY ====="

test -s "$SSH_KEY"
test -s "$SSH_KEY.pub"

echo "Operational SSH key pair: AVAILABLE"

echo "===== CENTRAL CONFIGURATION ====="

bash "$ROOT/scripts/validate-config.sh"

echo "===== TERRAFORM VALIDATION ====="

terraform -chdir="$ROOT/infra" validate

echo "===== CA4 DEPLOYMENT PREFLIGHT: PASS ====="
