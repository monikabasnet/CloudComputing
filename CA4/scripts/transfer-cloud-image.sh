#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

echo "===== CLOUD PROCESSOR IMAGE TRANSFER ====="

docker save "$PROCESSOR_IMAGE" |
  gzip |
  cloud_ssh "gzip -dc | sudo k3s ctr images import -"

echo "===== CLOUD IMAGE VALIDATION ====="

cloud_ssh "sudo k3s crictl images | grep ca4-processor"

echo "===== CLOUD IMAGE TRANSFER: PASS ====="
