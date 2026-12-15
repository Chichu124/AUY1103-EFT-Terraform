# ==============================================================================
# BOOTSTRAP DE BACKEND REMOTO S3 + DYNAMODB (IE2.3.1)
# Ejecutar este directorio una vez antes de migrar el estado remoto.
# Nota AWS Academy (IL3.3): usa aws_cloudformation_stack para crear el bucket S3
# base evitando s3:GetBucketObjectLockConfiguration bloqueado por la SCP del lab.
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

resource "aws_cloudformation_stack" "tfstate_bucket" {
  name = substr("s3-${local.bucket_name}", 0, 128)

  template_body = jsonencode({
    AWSTemplateFormatVersion = "2010-09-09"
    Description              = "Bucket S3 de estado remoto Terraform compatible con SCP de AWS Academy"
    Resources = {
      BucketTfstate = {
        Type = "AWS::S3::Bucket"
        Properties = {
          BucketName = local.bucket_name
          Tags = [
            { Key = "Name", Value = local.bucket_name },
            { Key = "Asignatura", Value = "AUY1103" },
            { Key = "Proposito", Value = "TerraformRemoteState" },
            { Key = "Gestionado", Value = "Terraform" }
          ]
        }
      }
    }
  })

  tags = {
    Name       = local.bucket_name
    Asignatura = "AUY1103"
    Proposito  = "TerraformRemoteState"
    Gestionado = "Terraform"
  }
}

resource "aws_s3_bucket_versioning" "tfstate" {
  bucket = local.bucket_name

  versioning_configuration {
    status = "Enabled"
  }

  depends_on = [aws_cloudformation_stack.tfstate_bucket]
}

resource "aws_s3_bucket_server_side_encryption_configuration" "tfstate" {
  bucket = local.bucket_name

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }

  depends_on = [aws_cloudformation_stack.tfstate_bucket]
}

resource "aws_s3_bucket_public_access_block" "tfstate" {
  bucket = local.bucket_name

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true

  depends_on = [aws_cloudformation_stack.tfstate_bucket]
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
    bucket         = "${local.bucket_name}"
    key            = "auy1103/eft/terraform.tfstate"
    region         = "${var.region}"
    dynamodb_table = "${aws_dynamodb_table.lock.name}"
    encrypt        = true
  EOT

  depends_on = [
    aws_s3_bucket_versioning.tfstate,
    aws_s3_bucket_server_side_encryption_configuration.tfstate,
    aws_s3_bucket_public_access_block.tfstate
  ]
}
