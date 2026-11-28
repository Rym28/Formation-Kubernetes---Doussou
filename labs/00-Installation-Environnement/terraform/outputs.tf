output "instance_id" {
  description = "Identifiant de l'instance bootstrap"
  value       = aws_instance.bootstrap.id
}

output "public_ip" {
  description = "Adresse IP publique de bootstrap (change après un arrêt/redémarrage)"
  value       = aws_instance.bootstrap.public_ip
}

output "connect_url" {
  description = "Terminal EC2 Instance Connect dans le navigateur"
  value       = "https://${var.aws_region}.console.aws.amazon.com/ec2/home?region=${var.aws_region}#ConnectToInstance:instanceId=${aws_instance.bootstrap.id}"
}
