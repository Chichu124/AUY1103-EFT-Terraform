# ==============================================================================
# MÓDULO LOCAL: ./modules/almacenamiento
# Bucket S3 parametrizado para artefactos, respaldos y políticas de seguridad
# Nota AWS Academy (IL3.3): la creación base del bucket se encapsula mediante
# aws_cloudformation_stack (AWS::S3::Bucket) para evitar la consulta obligatoria
# s3:GetBucketObjectLockConfiguration bloqueada por la SCP del Learner Lab.
# ==============================================================================

resource "aws_cloudformation_stack" "bucket" {
  name = substr("s3-${var.nombre_bucket}", 0, 128)

  template_body = jsonencode({
    AWSTemplateFormatVersion = "2010-09-09"
    Description              = "Bucket S3 base compatible con SCP de AWS Academy Learner Lab"
    Resources = {
      BucketArtefactos = {
        Type = "AWS::S3::Bucket"
        Properties = {
          BucketName = var.nombre_bucket
          Tags = [
            for k, v in merge(var.tags, { Name = var.nombre_bucket }) : {
              Key   = k
              Value = v
            }
          ]
        }
      }
    }
    Outputs = {
      BucketName = {
        Value = { Ref = "BucketArtefactos" }
      }
      BucketArn = {
        Value = { "Fn::GetAtt" = ["BucketArtefactos", "Arn"] }
      }
    }
  })

  tags = merge(
    var.tags,
    {
      Name = var.nombre_bucket
    }
  )
}

resource "aws_s3_bucket_versioning" "this" {
  bucket = var.nombre_bucket

  versioning_configuration {
    status = var.habilitar_versionado ? "Enabled" : "Suspended"
  }

  depends_on = [aws_cloudformation_stack.bucket]
}

resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  bucket = var.nombre_bucket

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }

  depends_on = [aws_cloudformation_stack.bucket]
}

resource "aws_s3_bucket_public_access_block" "this" {
  bucket = var.nombre_bucket

  block_public_acls       = var.bloquear_acceso_publico
  block_public_policy     = var.bloquear_acceso_publico
  ignore_public_acls      = var.bloquear_acceso_publico
  restrict_public_buckets = var.bloquear_acceso_publico

  depends_on = [aws_cloudformation_stack.bucket]
}

resource "aws_s3_bucket_lifecycle_configuration" "this" {
  bucket = var.nombre_bucket

  rule {
    id     = "expiracion-artefactos"
    status = "Enabled"

    filter {}

    expiration {
      days = var.dias_retencion
    }

    noncurrent_version_expiration {
      noncurrent_days = var.dias_retencion
    }
  }

  depends_on = [aws_s3_bucket_versioning.this]
}

data "aws_iam_policy_document" "solo_tls" {
  count = var.forzar_tls ? 1 : 0

  statement {
    sid     = "DenegarTraficoSinTLS"
    effect  = "Deny"
    actions = ["s3:*"]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    resources = [
      "arn:aws:s3:::${var.nombre_bucket}",
      "arn:aws:s3:::${var.nombre_bucket}/*"
    ]

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "solo_tls" {
  count = var.forzar_tls ? 1 : 0

  bucket = var.nombre_bucket
  policy = data.aws_iam_policy_document.solo_tls[0].json

  depends_on = [aws_s3_bucket_public_access_block.this]
}
