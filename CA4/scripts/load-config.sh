#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

source "$ROOT/config/ca4.env"

export AWS_PROFILE
export AWS_DEFAULT_REGION="$AWS_REGION"

SSH_KEY="${CA4_SSH_KEY:-$HOME/.ssh/ca4_kubernetes_ed25519}"
