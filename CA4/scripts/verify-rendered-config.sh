#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/load-config.sh"

bash "$ROOT/scripts/validate-config.sh"
bash "$ROOT/scripts/render-config.sh"

echo "===== DEFAULT MANIFEST EQUIVALENCE ====="

python3 - "$ROOT" <<'PY'
from pathlib import Path
import sys

root = Path(sys.argv[1])
templates = root / "config/templates"
generated = root / "config/generated/manifests"

expected = {
    p.relative_to(templates)
    for p in templates.rglob("*.yaml")
}

actual = {
    p.relative_to(generated)
    for p in generated.rglob("*.yaml")
}

assert expected, "No templates found"
assert expected == actual, "Manifest inventory mismatch"

for relative in sorted(expected):
    assert (root / relative).read_bytes() == (
        generated / relative
    ).read_bytes(), f"Manifest difference: {relative}"

print(f"Matching manifests: {len(expected)}/{len(expected)}")
print("Default manifest equivalence: PASS")
PY

echo "===== GENERATED FILE GIT PROTECTION ====="

git -C "$ROOT" check-ignore -q \
  config/generated/manifests/sites/edge/kubernetes/producer-deployment.yaml

echo "Generated manifests excluded from Git: PASS"

echo "===== UNIFIED CONFIGURATION VALIDATION: PASS ====="
