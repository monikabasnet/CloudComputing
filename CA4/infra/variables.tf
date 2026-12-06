variable "aws_region" {
  description = "AWS deployment region"
  type        = string
}

variable "project_name" {
  description = "CA4 resource naming prefix"
  type        = string
}

variable "environment" {
  description = "Deployment environment"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
}

variable "root_volume_gib" {
  description = "Encrypted root disk size in GiB"
  type        = number

  validation {
    condition     = var.root_volume_gib >= 8
    error_message = "Root volume must be at least 8 GiB."
  }
}

variable "vpc_cidr" {
  description = "Cloud VPC IPv4 CIDR"
  type        = string
}

variable "subnet_cidr" {
  description = "Public subnet IPv4 CIDR"
  type        = string
}

variable "ssh_port" {
  description = "SSH server port"
  type        = number

  validation {
    condition     = var.ssh_port == 22
    error_message = "This deployment uses the default SSH port 22."
  }
}

variable "admin_cidr" {
  description = "Authorized edge public IPv4 address as /32"
  type        = string

  validation {
    condition = (
      can(cidrnetmask(var.admin_cidr)) &&
      endswith(var.admin_cidr, "/32")
    )
    error_message = "SSH source must be a valid IPv4 /32 CIDR."
  }
}

variable "ssh_public_key_path" {
  description = "Local SSH public key file"
  type        = string
}

variable "vpn_port" {
  description = "WireGuard UDP listening port"
  type        = number

  validation {
    condition     = var.vpn_port >= 1 && var.vpn_port <= 65535
    error_message = "VPN port must be between 1 and 65535."
  }
}

variable "ami_id" {
  description = "Pinned and tested Ubuntu AMI"
  type        = string

  validation {
    condition     = can(regex("^ami-[a-f0-9]+$", var.ami_id))
    error_message = "A valid AMI identifier is required."
  }
}
