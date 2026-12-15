# ==============================================================================
# OUTPUTS - EVALUACIÓN FINAL TRANSVERSAL (AUY1103)
# ==============================================================================

output "region_despliegue" {
  description = "Región AWS activa donde se aprovisionó la infraestructura"
  value       = data.aws_region.actual.region
}

output "url_alb_web" {
  description = "URL pública del balanceador para el sitio estático"
  value       = "http://${aws_lb.this["web"].dns_name}"
}

output "url_alb_api" {
  description = "URL pública del balanceador para la API Docker de backends"
  value       = "http://${aws_lb.this["api"].dns_name}"
}

output "instancia_estatica_id" {
  description = "ID de la instancia EC2 estática"
  value       = module.servidor_estatico.ids[0]
}

output "instancias_backend_ids" {
  description = "Lista de IDs de las instancias backend aprovisionadas"
  value       = module.servidores_backend.ids
}

output "subredes_publicas" {
  description = "Subredes públicas calculadas y desplegadas en la VPC"
  value       = local.subredes_publicas
}

output "subredes_datos" {
  description = "Subredes de base de datos calculadas condicionalmente"
  value       = local.subredes_datos
}

output "vpc_netmask" {
  description = "Máscara de red de la VPC calculada con cidrnetmask()"
  value       = cidrnetmask(var.vpc_cidr)
}

output "nat_gateway_estado" {
  description = "Estado e IP del NAT Gateway adaptado condicionalmente por ambiente"
  value = local.config_ambiente.habilitar_nat ? (
    length(module.vpc.nat_public_ips) > 0 ? module.vpc.nat_public_ips[0] : "NAT en aprovisionamiento"
  ) : format("NAT deshabilitado en %s (optimizacion de costos)", var.environment)
}

output "bucket_artefactos_nombre" {
  description = "Nombre del bucket S3 de artefactos y respaldos (seguro con try)"
  value       = try(module.bucket_artefactos[0].bucket_id, "Bucket S3 deshabilitado")
}

output "bd_endpoint" {
  description = "Punto de enlace (endpoint) de la base de datos MySQL (seguro con try)"
  value       = try(aws_db_instance.this[0].address, "Base de datos deshabilitada")
}

output "bd_snapshot_final" {
  description = "Nombre proyectado para el snapshot final al destruir la base de datos"
  value       = try(aws_db_instance.this[0].final_snapshot_identifier, "Sin snapshot")
}

output "bd_password" {
  description = "Contraseña maestra autogenerada de la base de datos"
  value       = random_password.db.result
  sensitive   = true
}

output "politica_seguridad_activa" {
  description = "Resumen JSON de la política de seguridad aplicada al ambiente"
  value = jsonencode({
    ambiente         = upper(var.environment)
    ssh_habilitado   = local.habilitar_ssh_efectivo
    cidr_admin       = local.habilitar_ssh_efectivo ? local.cidr_admin_efectivo : "N/A"
    puertos_publicos = local.puertos_publicos_efectivo
    imdsv2_requerido = local.politica_base.exigir_imdsv2
    s3_solo_tls      = local.politica_base.forzar_tls_s3
    rds_protegida    = local.rds_deletion_protection
  })
}

output "resumen_ambiente" {
  description = "Resumen consolidado formateado del ambiente desplegado"
  value = format(
    "%s (%s) | Web: %s | %d Backends: %s | BD: %s (%s) | SSH: %t | S3: %t",
    upper(var.environment),
    local.region_activa,
    local.tipo_instancia_web_efectivo,
    local.backends_count_efectivo,
    local.tipo_instancia_backend_efectivo,
    var.crear_subred_datos ? "MySQL 8.0" : "no",
    local.tipo_instancia_db_efectivo,
    local.habilitar_ssh_efectivo,
    var.crear_bucket_artefactos
  )
}
