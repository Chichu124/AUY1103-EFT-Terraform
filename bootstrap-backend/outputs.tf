output "bucket_tfstate" {
  description = "Bucket S3 creado para el almacenamiento remoto de terraform.tfstate"
  value       = local.bucket_name

  depends_on = [aws_cloudformation_stack.tfstate_bucket]
}

output "tabla_lock_dynamodb" {
  description = "Tabla DynamoDB creada para el bloqueo de estado (State Locking)"
  value       = aws_dynamodb_table.lock.name
}

output "siguiente_paso" {
  description = "Comando para migrar el estado raíz hacia el backend S3"
  value       = "En la raíz del proyecto: reemplazar backend local por backend \"s3\" {} en backend.tf y ejecutar: terraform init -migrate-state -backend-config=backend.hcl"
}
