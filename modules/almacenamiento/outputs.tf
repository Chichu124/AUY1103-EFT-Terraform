output "bucket_id" {
  description = "Nombre/ID del bucket S3 creado"
  value       = var.nombre_bucket

  depends_on = [aws_cloudformation_stack.bucket]
}

output "bucket_arn" {
  description = "ARN del bucket S3 creado"
  value       = "arn:aws:s3:::${var.nombre_bucket}"

  depends_on = [aws_cloudformation_stack.bucket]
}

output "bucket_domain_name" {
  description = "Nombre de dominio del bucket S3"
  value       = "${var.nombre_bucket}.s3.amazonaws.com"

  depends_on = [aws_cloudformation_stack.bucket]
}
