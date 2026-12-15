output "ids" {
  description = "Lista de IDs de las instancias EC2 creadas"
  value       = aws_instance.this[*].id
}

output "private_ips" {
  description = "Lista de IPs privadas de las instancias EC2 creadas"
  value       = aws_instance.this[*].private_ip
}

output "public_ips" {
  description = "Lista de IPs públicas de las instancias EC2 creadas"
  value       = aws_instance.this[*].public_ip
}
