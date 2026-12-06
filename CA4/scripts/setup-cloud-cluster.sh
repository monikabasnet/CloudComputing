#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "$0")/common.sh"

echo "===== CLOUD KUBERNETES INITIALIZATION ====="

cloud_ssh "
    set -e

    if command -v k3s >/dev/null 2>&1; then
        echo 'Existing K3s installation preserved'
        sudo systemctl start k3s
    else
        sudo apt-get update

        sudo apt-get install -y \
          wireguard-tools iptables curl iproute2

        INSTALLER=\$(mktemp)
        trap 'rm -f \"\$INSTALLER\"' EXIT

        curl -fsSL https://get.k3s.io \
          -o \"\$INSTALLER\"

        sudo env INSTALL_K3S_VERSION='$K3S_VERSION' \
          sh \"\$INSTALLER\" server \
          --disable=traefik \
          --disable=servicelb \
          --secrets-encryption \
          --cluster-cidr='$CLOUD_CLUSTER_CIDR' \
          --service-cidr='$CLOUD_SERVICE_CIDR'
    fi

    sudo systemctl is-active k3s

    sudo k3s kubectl wait \
      --for=condition=Ready nodes --all \
      --timeout=180s

    sudo k3s kubectl get nodes

    sudo k3s secrets-encrypt status
" </dev/null

echo "===== CLOUD CLUSTER INITIALIZATION: PASS ====="
