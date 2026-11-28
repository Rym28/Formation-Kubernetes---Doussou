variable "aws_region" {
  description = "Région AWS autorisée dans AWS Academy Learner Lab (us-east-1 ou us-west-2)"
  type        = string
  default     = "us-east-1"

  validation {
    condition     = contains(["us-east-1", "us-west-2"], var.aws_region)
    error_message = "Le Learner Lab n'autorise que us-east-1 et us-west-2."
  }
}

variable "instance_type" {
  description = "Type d'instance (t3.large : Minikube y tourne ; t3.medium suffit sans Minikube)"
  type        = string
  default     = "t3.large"
}

variable "disk_size" {
  description = "Taille du disque racine gp3 en Gio (images Docker et Minikube)"
  type        = number
  default     = 30
}

variable "key_name" {
  description = "Paire de clés SSH (vockey dans le Learner Lab) ; vide pour EC2 Instance Connect seul"
  type        = string
  default     = "vockey"
}

variable "auto_create_cluster" {
  description = "true : bootstrap monte aussi le cluster kubeadm ; false : outils seuls (Atelier 01 pas à pas)"
  type        = bool
  default     = true
}

variable "repo_url" {
  description = "Dépôt de la formation cloné sur l'instance"
  type        = string
  default     = "https://github.com/Rym28/kubernetes-training.git"
}
