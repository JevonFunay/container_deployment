terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }

  filter {
    name   = "availability-zone"
    values = ["us-east-1a", "us-east-1b", "us-east-1c", "us-east-1d", "us-east-1f"]
  }
}

data "aws_ami" "amazon_linux_2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_security_group" "k8s_sg" {
  name        = "inventaris-k8s-sg"
  description = "Allow SSH, HTTP, and HTTPS for Minikube Inventaris"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "SSH / EC2 Instance Connect"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTP (ACME HTTP-01 & redirect)"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTPS"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "inventaris-k8s-sg"
  }
}

resource "aws_instance" "k8s_server" {
  ami                         = data.aws_ami.amazon_linux_2023.id
  instance_type               = var.instance_type
  subnet_id                   = data.aws_subnets.default.ids[0]
  vpc_security_group_ids      = [aws_security_group.k8s_sg.id]
  key_name                    = var.key_name
  associate_public_ip_address = true

  root_block_device {
    volume_size = 20
    volume_type = "gp3"
  }

  user_data = templatefile("${path.module}/../scripts/user-data.sh", {
    repo_url            = var.repo_url
    db_name             = var.db_name
    db_user             = var.db_user
    db_password         = var.db_password
    mysql_root_password = var.mysql_root_password
  })

  tags = {
    Name = "inventaris-k8s-auto"
  }
}

data "aws_eip" "existing" {
  count     = var.elastic_ip != "" ? 1 : 0
  public_ip = var.elastic_ip
}

resource "aws_eip_association" "k8s_eip" {
  count               = var.elastic_ip != "" ? 1 : 0
  instance_id         = aws_instance.k8s_server.id
  allocation_id       = data.aws_eip.existing[0].id
  allow_reassociation = true
}
