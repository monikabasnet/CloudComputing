#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

source "$ROOT/scripts/load-config.sh"

PLAN="$ROOT/infra/ca4.tfplan"

echo "===== CA4 INFRASTRUCTURE DEPLOYMENT ====="

if [ ! -f "$PLAN" ]; then
  echo "ERROR: Saved Terraform plan not found."
  echo "Run scripts/plan.sh first."
  exit 1
fi

IDENTITY_ARN="$(aws sts get-caller-identity \
  --query Arn \
  --output text)"

case "$IDENTITY_ARN" in
  *:user/*|*:assumed-role/*)
    echo "AWS non-root authentication: PASS"
    ;;
  *)
    echo "ERROR: Unauthorized identity type."
    exit 1
    ;;
esac

unset IDENTITY_ARN

echo "===== SAVED PLAN SECURITY CHECK ====="

terraform -chdir="$ROOT/infra" show -json "$PLAN" |
jq -e '
  (.errored == false) and
  (
    [.resource_changes[]
    | select(.type == "aws_vpc_security_group_ingress_rule")
    | .change.after] as $rules
    | ($rules | length) == 1
    and $rules[0].ip_protocol == "tcp"
    and $rules[0].from_port == 22
    and $rules[0].to_port == 22
    and ($rules[0].cidr_ipv4 | endswith("/32"))
  ) and
  (
    [.resource_changes[]
    | select(.type == "aws_instance")
    | .change.after] as $instances
    | ($instances | length) == 1
    and $instances[0].metadata_options[0].http_tokens == "required"
    and $instances[0].root_block_device[0].encrypted == true
    and (
      if ($instances[0].instance_type | startswith("t"))
      then $instances[0].credit_specification[0].cpu_credits == "standard"
      else (($instances[0].credit_specification // []) | length) == 0
      end
    )
  ) and
  (
    [.resource_changes[]
    | select(.change.actions | index("delete"))]
    | length == 0
  )
' >/dev/null

echo "Saved plan security checks: PASS"

echo "AWS resources may incur charges."
echo "Review current instance pricing and available AWS credits before approval."

read -r -p "Type DEPLOY to approve infrastructure creation: " APPROVAL

if [ "$APPROVAL" != "DEPLOY" ]; then
  echo "Deployment cancelled."
  exit 1
fi

echo "===== TERRAFORM APPLY ====="

terraform -chdir="$ROOT/infra" apply \
  -input=false \
  "$PLAN"

echo "===== INFRASTRUCTURE DEPLOYMENT COMPLETE ====="

terraform -chdir="$ROOT/infra" output instance_type
terraform -chdir="$ROOT/infra" output aws_region
terraform -chdir="$ROOT/infra" output vpc_cidr
terraform -chdir="$ROOT/infra" output subnet_cidr
