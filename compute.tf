# ==============================================================================
# CÓMPUTO EC2 (MÓDULO LOCAL REUTILIZADO) - EFT (AUY1103)
# ==============================================================================

# 1. Servidor Web Estático (tamaño parametrizado: local.tipo_instancia_web_efectivo)
module "servidor_estatico" {
  source = "./modules/servidor"

  nombre             = "${local.prefijo}-web"
  cantidad           = 1
  tipo_instancia     = local.tipo_instancia_web_efectivo
  ami_id             = data.aws_ami.al2023.id
  subnet_ids         = module.vpc.public_subnets
  security_group_ids = [module.sg_ec2["web"].id]
  instance_profile   = var.usar_lab_instance_profile ? "LabInstanceProfile" : null
  exigir_imdsv2      = local.politica_base.exigir_imdsv2

  user_data = replace(
    templatefile("${path.module}/templates/user_data_estatico.sh.tftpl", {
      entorno             = upper(var.environment)
      region_nombre       = data.aws_region.actual.region
      empresa_nombre      = title(var.empresa)
      proyecto_nombre     = title(var.proyecto)
      integrantes_nombres = local.integrantes_web
      asignatura          = "AUY1103 - Infraestructura como Codigo I"
    }),
    "\r\n",
    "\n"
  )

  tags = {
    Rol = "SitioEstatico"
    App = "Web"
  }

  depends_on = [terraform_data.guardas_validacion]
}

# 2. Servidores Backend Docker (cantidad y tamaño parametrizados por ambiente)
module "servidores_backend" {
  source = "./modules/servidor"

  nombre             = "${local.prefijo}-backend"
  cantidad           = local.backends_count_efectivo
  tipo_instancia     = local.tipo_instancia_backend_efectivo
  ami_id             = data.aws_ami.al2023.id
  subnet_ids         = module.vpc.public_subnets
  security_group_ids = [module.sg_ec2["api"].id]
  instance_profile   = var.usar_lab_instance_profile ? "LabInstanceProfile" : null
  exigir_imdsv2      = local.politica_base.exigir_imdsv2

  user_data = replace(
    templatefile("${path.module}/templates/user_data_backend.sh.tftpl", {
      entorno         = upper(var.environment)
      region_nombre   = data.aws_region.actual.region
      proyecto_nombre = var.proyecto
    }),
    "\r\n",
    "\n"
  )

  tags = {
    Rol = "BackendDocker"
    App = "API"
  }

  depends_on = [terraform_data.guardas_validacion]
}
