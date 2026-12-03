#!/usr/bin/env bash

CA4_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

set -a
source "$CA4_ROOT/config/ca4.env"
set +a

export AWS_PROFILE="${AWS_PROFILE:-ca2}"
export AWS_DEFAULT_REGION="$AWS_REGION"
export AWS_PAGER=""

export TF_VAR_aws_region="$AWS_REGION"
export TF_VAR_project_name="$PROJECT_NAME"
export TF_VAR_environment="$ENVIRONMENT"
export TF_VAR_instance_type="$AWS_INSTANCE_TYPE"
export TF_VAR_root_volume_gib="$AWS_ROOT_VOLUME_GIB"
export TF_VAR_vpc_cidr="$VPC_CIDR"
export TF_VAR_subnet_cidr="$SUBNET_CIDR"
export TF_VAR_ssh_port="$SSH_PORT"
export TF_VAR_ssh_public_key_path="${CA4_SSH_PUBLIC_KEY_PATH:-$HOME/.ssh/ca4_ed25519.pub}"
