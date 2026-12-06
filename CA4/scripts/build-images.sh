#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/load-config.sh"

echo "===== BUILDING EDGE PRODUCER IMAGE ====="

docker build \
  --platform "$EDGE_IMAGE_PLATFORM" \
  -t "$PRODUCER_IMAGE" \
  "$ROOT/apps/producer"

echo "===== BUILDING CLOUD PROCESSOR IMAGE ====="

docker build \
  --platform "$CLOUD_IMAGE_PLATFORM" \
  -t "$PROCESSOR_IMAGE" \
  "$ROOT/apps/processor"

echo "===== IMAGE ARCHITECTURE VALIDATION ====="

PRODUCER_PLATFORM=$(docker image inspect \
  "$PRODUCER_IMAGE" \
  --format '{{.Os}}/{{.Architecture}}')

PROCESSOR_PLATFORM=$(docker image inspect \
  "$PROCESSOR_IMAGE" \
  --format '{{.Os}}/{{.Architecture}}')

test "$PRODUCER_PLATFORM" = "$EDGE_IMAGE_PLATFORM"
test "$PROCESSOR_PLATFORM" = "$CLOUD_IMAGE_PLATFORM"

echo "Producer platform: $PRODUCER_PLATFORM"
echo "Processor platform: $PROCESSOR_PLATFORM"

echo "===== APPLICATION IMAGE BUILD: PASS ====="
