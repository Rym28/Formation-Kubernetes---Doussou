# ==============================================================================
# Instance EC2 « bootstrap » : poste de travail de la formation sur AWS Academy
# Elle installe les outils (Docker, Minikube, kubectl, Terraform, AWS CLI, Helm)
# puis monte le cluster kubeadm avec scripts/bootstrap-ec2.sh.
# Lancée par « terraform apply » (Atelier 00, option C).
# ==============================================================================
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

# Image officielle Ubuntu Server 24.04 LTS (même source que les nœuds du cluster)
data "aws_ssm_parameter" "ubuntu_2404_ami" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}

data "aws_vpc" "default" {
  default = true
}

# SSH uniquement : terminal EC2 Instance Connect (navigateur) ou ssh depuis le PC
resource "aws_security_group" "bootstrap" {
  name        = "bootstrap-sg"
  description = "Poste bootstrap de la formation Kubernetes (SSH)"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "SSH et EC2 Instance Connect"
    from_port   = 22
    to_port     = 22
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
    Name    = "bootstrap-sg"
    Project = "Kubernetes-Bootstrap"
  }
}

resource "aws_instance" "bootstrap" {
  ami                         = data.aws_ssm_parameter.ubuntu_2404_ami.value
  instance_type               = var.instance_type
  key_name                    = var.key_name == "" ? null : var.key_name
  vpc_security_group_ids      = [aws_security_group.bootstrap.id]
  associate_public_ip_address = true

  # Rôle IAM du Learner Lab : AWS CLI et Terraform s'authentifient sans identifiants copiés
  iam_instance_profile = "LabInstanceProfile"

  root_block_device {
    volume_size           = var.disk_size
    volume_type           = "gp3"
    delete_on_termination = true
  }

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  user_data = <<-EOF
    #!/bin/bash
    git clone --depth 1 ${var.repo_url} /home/ubuntu/formation
    AUTO_CREATE_CLUSTER=${var.auto_create_cluster ? 1 : 0} bash /home/ubuntu/formation/labs/00-Installation-Environnement/scripts/bootstrap-ec2.sh
  EOF

  # L'instance garde l'état Terraform du cluster : une nouvelle AMI ou un changement
  # des données utilisateur ne doit jamais la recréer.
  lifecycle {
    ignore_changes = [ami, user_data]
  }

  tags = {
    Name    = "bootstrap"
    Project = "Kubernetes-Bootstrap"
  }
}
