#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/load-config.sh"

EVIDENCE="$ROOT/evidence/validation"

check_evidence() {
    local file="$1"
    local marker="$2"

    test -s "$EVIDENCE/$file"

    grep -Fxq "$marker" "$EVIDENCE/$file"

    echo "$file: PASS"
}

echo "===== CA4 REPRODUCIBILITY VALIDATION ====="

echo "===== CENTRAL CONFIGURATION ====="

bash "$ROOT/scripts/validate-config.sh" </dev/null

bash "$ROOT/scripts/render-config.sh" </dev/null

bash "$ROOT/scripts/verify-rendered-config.sh" </dev/null

echo "===== TERRAFORM VALIDATION ====="

terraform -chdir="$ROOT/infra" fmt -check
terraform -chdir="$ROOT/infra" validate

echo "===== DEPLOYMENT PREVIEW ====="

bash "$ROOT/scripts/deploy.sh" --plan </dev/null

echo "===== AUTOMATION INVENTORY ====="

count=0

for file in "$ROOT"/scripts/*.sh; do
    bash -n "$file"
    count=$((count + 1))
done

echo "Validated Bash scripts: $count"

echo "===== SAVED EXPERIMENT EVIDENCE ====="

check_evidence \
  deployment-automation-final.txt \
  "===== DEPLOYMENT AUTOMATION VALIDATION: PASS ====="

check_evidence \
  final-security-validation.txt \
  "===== CA4 SECURITY VALIDATION SUITE: PASS ====="

check_evidence \
  vpn-failure-drill.txt \
  "===== VPN FAILURE AND REST RECOVERY: PASS ====="

check_evidence \
  final-recovery-validation.txt \
  "===== COMPLETE POST-FAILURE VALIDATION: PASS ====="

check_evidence \
  lifecycle-resume-corrected.txt \
  "===== CORRECTED LIFECYCLE EXPERIMENT: PASS ====="

check_evidence \
  teardown-preview.txt \
  "===== CA4 SAFE TEARDOWN PREVIEW: PASS ====="

check_evidence \
  teardown-safety-guard.txt \
  "===== TEARDOWN SAFETY GUARD: PASS ====="

echo "===== PREVIOUS ASSIGNMENT INTEGRITY ====="

git -C "$ROOT/.." diff --exit-code \
  ca4-compose-ssh-baseline -- CA0 CA1 CA2 CA3

echo "CA0-CA3 unchanged: PASS"

echo "===== REPRODUCIBILITY SCOPE ====="

echo "Configuration rendering: VERIFIED"
echo "Deployment preview: VERIFIED"
echo "Existing system runtime: VERIFIED"
echo "VPN failure recovery: VERIFIED"
echo "EC2 pause and resume: VERIFIED"
echo "Teardown safety preview: VERIFIED"
echo "Fresh deployment from scratch: NOT TESTED"
echo "Permanent infrastructure destruction: NOT TESTED"

echo "===== CA4 REPRODUCIBILITY VALIDATION: PASS ====="
