output "cloud_public_ip" {
  description = "Cloud host public IPv4 address"
  value       = aws_instance.cloud.public_ip
}

output "cloud_private_ip" {
  description = "Cloud host private IPv4 address"
  value       = aws_instance.cloud.private_ip
}

output "cloud_public_dns" {
  description = "Cloud host public DNS name"
  value       = aws_instance.cloud.public_dns
}

output "ssh_user" {
  description = "Default Ubuntu SSH user"
  value       = "ubuntu"
}

output "vpc_cidr" {
  description = "Deployed VPC CIDR"
  value       = aws_vpc.ca4.cidr_block
}

output "subnet_cidr" {
  description = "Deployed subnet CIDR"
  value       = aws_subnet.public.cidr_block
}

output "instance_type" {
  description = "Deployed EC2 instance type"
  value       = aws_instance.cloud.instance_type
}

output "aws_region" {
  description = "Deployment region"
  value       = var.aws_region
}

output "ami_id" {
  description = "Actual Ubuntu AMI selected for deployment"
  value       = nonsensitive(aws_instance.cloud.ami)
}
