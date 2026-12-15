# ==============================================================================
# BACKEND DE ESTADO DE TERRAFORM (IE2.3.1)
# ==============================================================================
# Por defecto se configura el backend local explícito para que `terraform init`
# y `terraform test` funcionen de inmediato sin dependencias previas.
#
# Para migrar a backend remoto S3 + bloqueo DynamoDB en clase:
#   1. Ejecutar `bootstrap-backend/` para crear el bucket S3 y la tabla DynamoDB.
#   2. Comentar el bloque `backend "local"` y descomentar `backend "s3" {}`.
#   3. Ejecutar: terraform init -migrate-state -backend-config=backend.hcl
# ==============================================================================

terraform {
  # backend "local" {
  #   path = "terraform.tfstate"
  # }

  backend "s3" {}
}
