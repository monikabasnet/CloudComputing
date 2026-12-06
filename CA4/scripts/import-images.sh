#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

echo "===== LOCAL APPLICATION IMAGE VALIDATION ====="

docker image inspect "$PRODUCER_IMAGE" >/dev/null
docker image inspect "$PROCESSOR_IMAGE" >/dev/null

echo "===== EDGE PRODUCER IMAGE IMPORT ====="

k3d image import "$PRODUCER_IMAGE" \
  -c "$EDGE_CLUSTER"

echo "===== CLOUD PROCESSOR IMAGE IMPORT ====="

bash "$ROOT/scripts/transfer-cloud-image.sh"

echo "===== APPLICATION IMAGE IMPORT: PASS ====="
