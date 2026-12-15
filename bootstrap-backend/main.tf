# ==============================================================================
# BOOTSTRAP DE BACKEND REMOTO S3 + DYNAMODB (IE2.3.1)
# Ejecutar este directorio una vez antes de migrar el estado remoto.
# ==============================================================================

terraform {
  required_version = ">= 1.9"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    local = {
      source  = "hashicorp/local"
      version = "~> 2.5"
    }
  }
}

provider "aws" {
  region = var.region
}

data "aws_caller_identity" "actual" {}

locals {
  bucket_name = lower(format("%s-%s-tfstate-%s", var.empresa, var.proyecto, data.aws_caller_identity.actual.account_id))
  table_name  = lower(format("%s-%s-tfstate-lock", var.empresa, var.proyecto))
}

resource "aws_s3_bucket" "tfstate" {
  bucket        = local.bucket_name
  force_destroy = true

  tags = {
    Name        = local.bucket_name
    Asignatura  = "AUY1103"
    Proposito   = "TerraformRemoteState"
    Gestionado  = "Terraform"
  }
}

resource "aws_s3_bucket_versioning" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "tfstate" {
  bucket = aws_s3_bucket.tfstate.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_dynamodb_table" "lock" {
  name         = local.table_name
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "LockID"

  attribute {
    name = "LockID"
    type = "S"
  }

  tags = {
    Name       = local.table_name
    Asignatura = "AUY1103"
    Proposito  = "TerraformStateLock"
  }
}

# Genera automáticamente ../backend.hcl con los nombres reales creados en AWS
resource "local_file" "backend_hcl" {
  filename = "${path.module}/../backend.hcl"
  content  = <<-EOT
    bucket         = "${aws_s3_bucket.tfstate.id}"
    key            = "auy1103/eft/terraform.tfstate"
    region         = "${var.region}"
    dynamodb_table = "${aws_dynamodb_table.lock.name}"
    encrypt        = true
  EOT
}
