# ==============================================================================
# LOCAL VALUES Y FUNCIONES BUILT-IN - EVALUACIÓN FINAL TRANSVERSAL (AUY1103)
# ==============================================================================

locals {
  # ----------------------------------------------------------------------------
  # 1. Convención de nombres y etiquetas estandarizadas
  # ----------------------------------------------------------------------------
  prefijo_crudo = format("%s-%s-%s", var.empresa, var.proyecto, var.environment)
  prefijo       = lower(replace(trimspace(local.prefijo_crudo), " ", "-"))

  # Acortamiento a un máximo de 32 caracteres para ALB y Target Groups (substr)
  nombre_alb_web = substr(format("%s-web-alb", local.prefijo), 0, 32)
  nombre_alb_api = substr(format("%s-api-alb", local.prefijo), 0, 32)
  nombre_tg_web  = substr(format("%s-web-tg", local.prefijo), 0, 32)
  nombre_tg_api  = substr(format("%s-api-tg", local.prefijo), 0, 32)

  # Resolución de región efectiva (override explícito o mapa por ambiente)
  region_activa = coalesce(
    var.region,
    lookup(var.regiones_por_ambiente, var.environment, "us-east-1")
  )

  # Tags comunes centralizados con merge(), upper(), title() y join()
  # Nota: AWS ELBv2/RDS rechaza comas en valores de tags; se usa ' - ' en join().
  tags_comunes = merge(
    {
      Environment   = upper(var.environment)
      Owner         = title(join(" - ", var.integrantes))
      Project       = var.proyecto
      Empresa       = var.empresa
      Region        = local.region_activa
      Asignatura    = "AUY1103"
      GestionadoPor = "Terraform"
      Workspace     = terraform.workspace
    },
    var.tags_extra
  )

  integrantes_web = title(join(" y ", var.integrantes))

  # ----------------------------------------------------------------------------
  # 2. Matriz de configuración para los 4 ambientes: dev, qa, staging, prod
  # ----------------------------------------------------------------------------
  es_prod = var.environment == "prod"

  matriz_ambientes = {
    dev = {
      backends_count        = 2
      cantidad_zonas        = 2
      backup_retention_days = 1
      habilitar_nat         = false
      rds_multi_az          = false
      s3_force_destroy      = true
      s3_versionado         = false
      s3_retencion_dias     = 7
    }
    qa = {
      backends_count        = 3
      cantidad_zonas        = 2
      backup_retention_days = 3
      habilitar_nat         = false
      rds_multi_az          = false
      s3_force_destroy      = true
      s3_versionado         = true
      s3_retencion_dias     = 15
    }
    staging = {
      backends_count        = 3
      cantidad_zonas        = 3
      backup_retention_days = 5
      habilitar_nat         = false
      rds_multi_az          = false
      s3_force_destroy      = true
      s3_versionado         = true
      s3_retencion_dias     = 30
    }
    prod = {
      backends_count        = 4
      cantidad_zonas        = 3
      backup_retention_days = 7
      habilitar_nat         = true
      rds_multi_az          = true
      s3_force_destroy      = false
      s3_versionado         = true
      s3_retencion_dias     = 90
    }
  }

  config_ambiente = lookup(local.matriz_ambientes, var.environment, local.matriz_ambientes.dev)

  # ----------------------------------------------------------------------------
  # 3. Resolución parametrizada de tamaños de instancia y réplicas
  # ----------------------------------------------------------------------------
  tamanos_ambiente = lookup(
    var.tamanos_instancia_por_ambiente,
    var.environment,
    var.tamanos_instancia_por_ambiente.dev
  )

  tipo_instancia_web_efectivo     = coalesce(var.tipo_instancia_web, local.tamanos_ambiente.web)
  tipo_instancia_backend_efectivo = coalesce(var.tipo_instancia_backend, local.tamanos_ambiente.backend)
  tipo_instancia_db_efectivo      = coalesce(var.tipo_instancia_db, local.tamanos_ambiente.db)
  backends_count_efectivo         = coalesce(var.backends_count, local.config_ambiente.backends_count)
  cantidad_zonas_efectiva         = coalesce(var.cantidad_zonas, local.config_ambiente.cantidad_zonas)
  backup_retention_days           = local.config_ambiente.backup_retention_days

  # Lista única de familias/tipos EC2 requeridos para consultar oferta real en AZs
  tipos_instancia_ec2_unicos = distinct([
    local.tipo_instancia_web_efectivo,
    local.tipo_instancia_backend_efectivo
  ])

  # ----------------------------------------------------------------------------
  # 4. Red: Cálculo de Zonas y Subredes mediante slice(), sort() y cidrsubnet()
  # ----------------------------------------------------------------------------
  azs_validas = [
    for az in data.aws_availability_zones.available.names :
    az if contains(data.aws_ec2_instance_type_offerings.ec2.locations, az)
  ]

  azs_seleccionadas = slice(sort(local.azs_validas), 0, local.cantidad_zonas_efectiva)

  subredes_publicas = [
    for i in range(local.cantidad_zonas_efectiva) :
    cidrsubnet(var.vpc_cidr, 4, i)
  ]

  subredes_privadas = local.config_ambiente.habilitar_nat ? [
    for i in range(local.cantidad_zonas_efectiva) :
    cidrsubnet(var.vpc_cidr, 4, i + 4)
  ] : []

  subredes_datos = var.crear_subred_datos ? [
    for i in range(local.cantidad_zonas_efectiva) :
    cidrsubnet(var.vpc_cidr, 4, i + 8)
  ] : []

  # ----------------------------------------------------------------------------
  # 5. Políticas de Seguridad Parametrizadas
  # ----------------------------------------------------------------------------
  politica_base = lookup(var.politicas_seguridad_por_ambiente, var.environment, var.politicas_seguridad_por_ambiente.dev)

  habilitar_ssh_efectivo    = coalesce(var.habilitar_ssh, local.politica_base.habilitar_ssh)
  puertos_publicos_efectivo = coalesce(var.puertos_publicos, local.politica_base.puertos_publicos)

  cidr_admin_detectado = try(
    format("%s/32", chomp(data.http.ip_estudiante[0].response_body)),
    "0.0.0.0/0"
  )
  cidr_admin_efectivo = coalesce(var.cidr_admin, local.cidr_admin_detectado)

  # Reglas públicas generadas dinámicamente desde la lista de puertos permitidos
  reglas_alb_publicas = [
    for puerto in local.puertos_publicos_efectivo : {
      descripcion = format("Acceso publico TCP/%d (%s)", puerto, upper(var.environment))
      from_port   = puerto
      to_port     = puerto
      protocol    = "tcp"
      cidr_blocks = local.politica_base.cidrs_publicos
    }
  ]

  # Regla SSH administrativa condicional (solo si la política habilita SSH)
  reglas_ssh_condicionales = local.habilitar_ssh_efectivo ? [
    {
      descripcion = "Administracion SSH desde IP autorizada"
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = [local.cidr_admin_efectivo]
    }
  ] : []

  # ----------------------------------------------------------------------------
  # 6. Parámetros de Persistencia y Protección RDS
  # ----------------------------------------------------------------------------
  rds_multi_az            = local.config_ambiente.rds_multi_az
  rds_deletion_protection = local.politica_base.proteccion_borrado_rds

  # En dev depende de var.conservar_datos; en qa, staging y prod siempre guarda snapshot final
  rds_skip_final_snapshot = !(contains(["qa", "staging", "prod"], var.environment) || var.conservar_datos)

  # ----------------------------------------------------------------------------
  # 7. Definición declarativa unificada de Load Balancers (for_each)
  # ----------------------------------------------------------------------------
  albs = {
    web = {
      nombre      = local.nombre_alb_web
      tg_nombre   = local.nombre_tg_web
      sg_id       = module.sg_alb["web"].id
      rol         = "BalanceadorWeb"
      cantidad    = 1
      target_ids  = module.servidor_estatico.ids
      descripcion = "ALB Sitio Web Estatico"
    }
    api = {
      nombre      = local.nombre_alb_api
      tg_nombre   = local.nombre_tg_api
      sg_id       = module.sg_alb["api"].id
      rol         = "BalanceadorAPI"
      cantidad    = local.backends_count_efectivo
      target_ids  = module.servidores_backend.ids
      descripcion = "ALB Backends API Docker"
    }
  }

  alb_attachments = {
    for item in flatten([
      for alb_key, alb_cfg in local.albs : [
        for idx in range(alb_cfg.cantidad) : {
          key     = format("%s-%02d", alb_key, idx + 1)
          alb_key = alb_key
          idx     = idx
        }
      ]
    ]) : item.key => item
  }
}
