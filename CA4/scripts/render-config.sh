#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/load-config.sh"

python3 - "$ROOT" <<'PY'
import re
import sys
from pathlib import Path

root = Path(sys.argv[1])

config = {}

for line in (root / "config/ca4.env").read_text().splitlines():
    line = line.strip()

    if not line or line.startswith("#"):
        continue

    key, value = line.split("=", 1)

    assert key not in config, f"Duplicate setting: {key}"

    config[key] = value

templates = root / "config/templates"
output = root / "config/generated/manifests"

pattern = re.compile(r"@@([A-Z][A-Z0-9_]*)@@")

count = 0

for source in sorted(templates.rglob("*.yaml")):
    relative = source.relative_to(templates)
    target = output / relative

    text = source.read_text()

    def substitute(match):
        key = match.group(1)

        assert key in config, f"Undefined configuration: {key}"

        return config[key]

    rendered = pattern.sub(substitute, text)

    assert "@@" not in rendered, f"Unresolved placeholder: {relative}"

    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(rendered)

    count += 1
    print(f"Rendered: {relative}")

assert count > 0

print(f"Rendered manifests: {count}")
print("Undefined configuration references: NONE")
print("Unresolved placeholders: NONE")
print("===== CONFIGURATION RENDERING: PASS =====")
PY
