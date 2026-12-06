#!/usr/bin/env bash
set -euo pipefail
umask 077

source "$(dirname "$0")/load-config.sh"

MODE="${1:---plan}"

PLAN="$ROOT/infra/ca4-provision.tfplan"
LOG_DIR="$ROOT/config/generated/diagnostics"

mkdir -p "$LOG_DIR"

test -s "$ROOT/infra/terraform.tfvars.json"

git -C "$ROOT" check-ignore -q \
  infra/terraform.tfvars.json

export TF_VAR_vpn_port="$VPN_PORT"

case "$MODE" in
    --plan)
        echo "===== CA4 INFRASTRUCTURE PROVISIONING PLAN ====="

        terraform -chdir="$ROOT/infra" validate

        terraform -chdir="$ROOT/infra" plan \
          -input=false \
          -no-color \
          -out="$PLAN" \
          >"$LOG_DIR/provision-plan.log" 2>&1

        terraform -chdir="$ROOT/infra" show -json "$PLAN" |
        python3 -c '
import json
import sys

plan = json.load(sys.stdin)

resources = [
    r for r in plan.get("resource_changes", [])
    if r.get("mode") == "managed"
]

creates = updates = deletes = 0

for r in resources:
    actions = r["change"]["actions"]

    if actions != ["no-op"]:
        print(r["address"] + ": " + ", ".join(actions))

    creates += "create" in actions
    updates += "update" in actions
    deletes += "delete" in actions

print("Resources to create:", creates)
print("Resources to update:", updates)
print("Resources to delete:", deletes)

assert deletes == 0, "Destructive plan rejected"

print("Destructive resource actions: NONE")
print("Infrastructure plan: NOT APPLIED")
'

        echo "===== INFRASTRUCTURE PLAN VALIDATION: PASS ====="
        ;;

    *)
        echo "Usage: $0 --plan"
        echo "Infrastructure apply requires separate manual approval."
        exit 1
        ;;
esac
