terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "Terraform"
      Assignment  = "CA4"
    }
  }
}


resource "aws_vpc" "ca4" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.project_name}-vpc"
  }
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.ca4.id
  cidr_block              = var.subnet_cidr
  map_public_ip_on_launch = false

  tags = {
    Name = "${var.project_name}-public"
  }
}

resource "aws_internet_gateway" "ca4" {
  vpc_id = aws_vpc.ca4.id

  tags = {
    Name = "${var.project_name}-igw"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.ca4.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.ca4.id
  }

  tags = {
    Name = "${var.project_name}-public-rt"
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_security_group" "cloud" {
  name        = "${var.project_name}-cloud-sg"
  description = "CA4 cloud host with restricted SSH access"
  vpc_id      = aws_vpc.ca4.id

  tags = {
    Name = "${var.project_name}-cloud-sg"
  }
}

resource "aws_vpc_security_group_ingress_rule" "ssh" {
  security_group_id = aws_security_group.cloud.id
  description       = "SSH from authorized edge IPv4"
  cidr_ipv4         = var.admin_cidr
  from_port         = var.ssh_port
  to_port           = var.ssh_port
  ip_protocol       = "tcp"
}


resource "aws_vpc_security_group_ingress_rule" "wireguard" {
  security_group_id = aws_security_group.cloud.id
  description       = "WireGuard from authorized edge IPv4"
  cidr_ipv4         = var.admin_cidr
  from_port         = var.vpn_port
  to_port           = var.vpn_port
  ip_protocol       = "udp"
}

resource "aws_vpc_security_group_egress_rule" "outbound" {
  security_group_id = aws_security_group.cloud.id
  description       = "Outbound access for updates and image pulls"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}

resource "aws_key_pair" "ca4" {
  key_name   = "${var.project_name}-key"
  public_key = file(pathexpand(var.ssh_public_key_path))
}

resource "aws_instance" "cloud" {

  lifecycle {
    prevent_destroy = true
  }

  ami                         = var.ami_id
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.public.id
  associate_public_ip_address = true
  vpc_security_group_ids      = [aws_security_group.cloud.id]
  key_name                    = aws_key_pair.ca4.key_name

  dynamic "credit_specification" {
    for_each = startswith(var.instance_type, "t") ? [1] : []

    content {
      cpu_credits = "standard"
    }
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.root_volume_gib
    encrypted             = true
    delete_on_termination = true
  }

  tags = {
    Name = "${var.project_name}-cloud"
    Site = "cloud"
  }

  depends_on = [
    aws_route_table_association.public,
    aws_vpc_security_group_ingress_rule.ssh,
    aws_vpc_security_group_egress_rule.outbound
  ]
}
