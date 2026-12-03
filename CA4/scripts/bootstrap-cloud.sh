#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

source "$ROOT/scripts/load-config.sh"

CLOUD_IP="$(terraform -chdir="$ROOT/infra" output -raw cloud_public_ip)"
CLOUD_USER="$(terraform -chdir="$ROOT/infra" output -raw ssh_user)"

echo "===== CA4 CLOUD BOOTSTRAP ====="

ssh -i "$HOME/.ssh/ca4_ed25519" \
  -o IdentitiesOnly=yes \
  -o StrictHostKeyChecking=yes \
  -o ConnectTimeout=15 \
  "$CLOUD_USER@$CLOUD_IP" 'bash -s' <<'REMOTE'

set -euo pipefail

echo "===== WAITING FOR CLOUD INITIALIZATION ====="
sudo cloud-init status --wait

echo "===== INSTALLING DOCKER DEPENDENCIES ====="

sudo apt-get update
sudo apt-get install -y ca-certificates curl

sudo install -m 0755 -d /etc/apt/keyrings

sudo curl -fsSL \
  https://download.docker.com/linux/ubuntu/gpg \
  -o /etc/apt/keyrings/docker.asc

sudo chmod a+r /etc/apt/keyrings/docker.asc

echo "===== CONFIGURING DOCKER REPOSITORY ====="

echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable" |
  sudo tee /etc/apt/sources.list.d/docker.list >/dev/null

sudo apt-get update

echo "===== INSTALLING DOCKER ENGINE ====="

sudo apt-get install -y \
  docker-ce \
  docker-ce-cli \
  containerd.io \
  docker-buildx-plugin \
  docker-compose-plugin

sudo systemctl enable --now docker

echo "===== DOCKER RUNTIME VERIFICATION ====="

sudo docker --version
sudo docker compose version

echo "===== DOCKER SERVICE STATUS ====="
sudo systemctl is-active docker
sudo systemctl is-enabled docker

echo "===== CONTAINER EXECUTION TEST ====="
sudo docker run --rm hello-world

echo "===== CLOUD BOOTSTRAP COMPLETE ====="

REMOTE
