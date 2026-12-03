#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

source "$ROOT/scripts/load-config.sh"

echo "===== CA4 TERRAFORM PRE-FLIGHT ====="

echo "AWS profile: $AWS_PROFILE"
echo "AWS region: $AWS_REGION"
echo "Instance type: $AWS_INSTANCE_TYPE"
echo "Root volume: $AWS_ROOT_VOLUME_GIB GiB"
echo "VPC CIDR: $VPC_CIDR"
echo "Subnet CIDR: $SUBNET_CIDR"

# Verify authentication without exposing identity details.
IDENTITY_ARN="$(aws sts get-caller-identity \
  --query Arn \
  --output text)"

case "$IDENTITY_ARN" in
  *:root)
    echo "ERROR: Root identity is not permitted."
    exit 1
    ;;
  *:user/*|*:assumed-role/*)
    echo "AWS non-root authentication: PASS"
    ;;
  *)
    echo "ERROR: Unexpected AWS identity type."
    exit 1
    ;;
esac

unset IDENTITY_ARN

# Verify the SSH public key.
if [ ! -f "$TF_VAR_ssh_public_key_path" ]; then
  echo "ERROR: SSH public key not found."
  exit 1
fi

ssh-keygen -l -f "$TF_VAR_ssh_public_key_path" >/dev/null
echo "SSH public key: PASS"

# Discover the current edge public IPv4 address.
PUBLIC_IP="$(curl -4 -fsS \
  --connect-timeout 10 \
  --max-time 20 \
  https://checkip.amazonaws.com | tr -d '[:space:]')"

python3 - "$PUBLIC_IP" <<'PY'
import ipaddress
import sys

address = ipaddress.IPv4Address(sys.argv[1])

if not address.is_global:
    raise SystemExit("ERROR: Expected a public IPv4 address.")

print("Public IPv4 validation: PASS")
PY

export TF_VAR_admin_cidr="${PUBLIC_IP}/32"

echo "SSH source restriction: IPv4 /32"
echo "===== TERRAFORM VALIDATION ====="

terraform -chdir="$ROOT/infra" init -input=false
terraform -chdir="$ROOT/infra" validate

echo "===== TERRAFORM PLAN ====="

terraform -chdir="$ROOT/infra" plan \
  -input=false \
  -out=ca4.tfplan

echo "===== PLAN COMPLETE ====="
echo "No infrastructure has been created."
echo "Review the saved plan before applying."
