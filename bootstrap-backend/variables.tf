variable "region" {
  description = "Región AWS para alojar el bucket S3 y la tabla DynamoDB del backend remoto"
  type        = string
  default     = "us-east-1"
}

variable "empresa" {
  description = "Identificador corto de la empresa"
  type        = string
  default     = "duoc"
}

variable "proyecto" {
  description = "Identificador corto del proyecto"
  type        = string
  default     = "plataforma"
}
