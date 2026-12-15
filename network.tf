# ==============================================================================
# RED Y SEGURIDAD MODULARIZADA - EVALUACIÓN FINAL TRANSVERSAL (AUY1103)
# ==============================================================================

# Guarda de precondiciones de ciclo de vida e integridad entre workspace y entorno
resource "terraform_data" "guardas_validacion" {
  input = {
    environment = var.environment
    region      = local.region_activa
  }

  lifecycle {
    precondition {
      condition     = terraform.workspace == "default" || terraform.workspace == var.environment
      error_message = "Workspace activo '${terraform.workspace}' no coincide con el ambiente '${var.environment}'. Selecciona el workspace correcto (terraform workspace select ${var.environment}) o usa 'default'."
    }

    precondition {
      condition     = !local.es_prod || !can(regex("^t[23]\\.(nano|micro)$", local.tipo_instancia_backend_efectivo))
      error_message = "Política corporativa violada: En producción (prod) no se permiten instancias micro o nano para los backends."
    }

    precondition {
      condition     = !contains(["staging", "prod"], var.environment) || var.crear_subred_datos
      error_message = "Política de persistencia: Los ambientes 'staging' y 'prod' requieren subredes privadas de datos y RDS activos."
    }
  }
}

# ------------------------------------------------------------------------------
# Módulo VPC del Registro Público Oficial (terraform-aws-modules/vpc/aws ~> 6.0)
# ------------------------------------------------------------------------------
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.0"

  name = "${local.prefijo}-vpc"
  cidr = var.vpc_cidr

  azs              = local.azs_seleccionadas
  public_subnets   = local.subredes_publicas
  private_subnets  = local.subredes_privadas
  database_subnets = local.subredes_datos

  create_database_subnet_group       = var.crear_subred_datos
  database_subnet_group_name         = "${local.prefijo}-db-subnets"
  create_database_subnet_route_table = var.crear_subred_datos

  # NAT Gateway condicional: solo activo en producción (ahorro Learner Lab)
  enable_nat_gateway     = local.config_ambiente.habilitar_nat
  single_nat_gateway     = true
  one_nat_gateway_per_az = false

  enable_dns_hostnames    = true
  enable_dns_support      = true
  map_public_ip_on_launch = true

  tags = local.tags_comunes
}

# ------------------------------------------------------------------------------
# Security Groups Refactorizados con Módulo Local ./modules/seguridad
# ------------------------------------------------------------------------------

# 1. Security Groups de ALBs (Web y API) iterados con for_each
module "sg_alb" {
  for_each = toset(["web", "api"])
  source   = "./modules/seguridad"

  nombre              = format("%s-alb-%s-sg", local.prefijo, each.key)
  descripcion         = format("Trafico publico hacia ALB %s (%s)", upper(each.key), upper(var.environment))
  vpc_id              = module.vpc.vpc_id
  reglas_ingress_cidr = local.reglas_alb_publicas
  tags                = local.tags_comunes
}

# 2. Security Groups de EC2 (Web y API) iterados con for_each + SSH condicional
module "sg_ec2" {
  for_each = toset(["web", "api"])
  source   = "./modules/seguridad"

  nombre      = format("%s-ec2-%s-sg", local.prefijo, each.key)
  descripcion = format("Acceso HTTP desde ALB %s y SSH condicional (%s)", upper(each.key), upper(var.environment))
  vpc_id      = module.vpc.vpc_id

  reglas_ingress_sg = [
    {
      descripcion     = format("HTTP exclusivamente desde ALB %s", upper(each.key))
      from_port       = 80
      to_port         = 80
      protocol        = "tcp"
      security_groups = [module.sg_alb[each.key].id]
    }
  ]

  reglas_ingress_cidr = local.reglas_ssh_condicionales
  tags                = local.tags_comunes
}

# 3. Security Group de Base de Datos RDS MySQL (condicional según var.crear_subred_datos)
module "sg_rds" {
  count  = var.crear_subred_datos ? 1 : 0
  source = "./modules/seguridad"

  nombre      = "${local.prefijo}-rds-sg"
  descripcion = "Acceso MySQL 3306 permitido solo desde capas EC2 de aplicacion"
  vpc_id      = module.vpc.vpc_id

  reglas_ingress_sg = [
    {
      descripcion     = "MySQL desde servidores backend API y Web"
      from_port       = 3306
      to_port         = 3306
      protocol        = "tcp"
      security_groups = [module.sg_ec2["api"].id, module.sg_ec2["web"].id]
    }
  ]

  tags = local.tags_comunes
}
