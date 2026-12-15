# ==============================================================================
# ALMACENAMIENTO S3 Y POLÍTICAS DE SEGURIDAD (NUEVO RECURSO EFT) - AUY1103
# ==============================================================================

resource "random_id" "bucket_sufijo" {
  byte_length = 3
}

module "bucket_artefactos" {
  count  = var.crear_bucket_artefactos ? 1 : 0
  source = "./modules/almacenamiento"

  nombre_bucket = substr(
    format("%s-artefactos-%s-%s", local.prefijo, data.aws_caller_identity.actual.account_id, random_id.bucket_sufijo.hex),
    0,
    63
  )

  force_destroy           = local.config_ambiente.s3_force_destroy
  habilitar_versionado    = local.config_ambiente.s3_versionado
  bloquear_acceso_publico = local.politica_base.bloquear_acceso_publico_s3
  forzar_tls              = local.politica_base.forzar_tls_s3
  dias_retencion          = local.config_ambiente.s3_retencion_dias

  tags = merge(
    local.tags_comunes,
    {
      Rol = "AlmacenamientoArtefactos"
    }
  )

  depends_on = [terraform_data.guardas_validacion]
}
