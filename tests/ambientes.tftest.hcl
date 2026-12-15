# ==============================================================================
# PRUEBAS UNITARIAS Y DE CONTRATO SIN COSTO (mock_provider) - EFT (AUY1103)
# Ejecutar: terraform init && terraform test
# ==============================================================================

mock_provider "aws" {
  mock_data "aws_availability_zones" {
    defaults = {
      names = ["us-east-1a", "us-east-1b", "us-east-1c", "us-east-1d"]
    }
  }
  mock_data "aws_ec2_instance_type_offerings" {
    defaults = {
      locations = ["us-east-1a", "us-east-1b", "us-east-1c"]
    }
  }
  mock_data "aws_ami" {
    defaults = {
      id           = "ami-0a1b2c3d4e5f60718"
      architecture = "x86_64"
    }
  }
  mock_data "aws_region" {
    defaults = {
      region = "us-east-1"
    }
  }
  mock_data "aws_partition" {
    defaults = {
      partition  = "aws"
      dns_suffix = "amazonaws.com"
    }
  }
  mock_data "aws_caller_identity" {
    defaults = {
      account_id = "123456789012"
    }
  }
  mock_data "aws_iam_policy_document" {
    defaults = {
      json = "{\"Version\":\"2012-10-17\",\"Statement\":[]}"
    }
  }
  mock_resource "aws_lb" {
    defaults = {
      arn      = "arn:aws:elasticloadbalancing:us-east-1:123456789012:loadbalancer/app/duoc-web/50dc6c495c0c9188"
      dns_name = "duoc-web-123456.us-east-1.elb.amazonaws.com"
    }
  }
  mock_resource "aws_lb_target_group" {
    defaults = {
      arn = "arn:aws:elasticloadbalancing:us-east-1:123456789012:targetgroup/duoc-tg/73e2d6bc24d8a067"
    }
  }
  mock_resource "aws_s3_bucket" {
    defaults = {
      id  = "duoc-plataforma-dev-artefactos-123456789012-abc123"
      arn = "arn:aws:s3:::duoc-plataforma-dev-artefactos-123456789012-abc123"
    }
  }
}

mock_provider "http" {
  mock_data "http" {
    defaults = {
      response_body = "203.0.113.10\n"
    }
  }
}

variables {
  empresa     = "duoc"
  proyecto    = "plataforma"
  integrantes = ["abraham ravelo", "albert ruiz"]
  vpc_cidr    = "10.0.0.0/16"
}

run "ambiente_dev" {
  command = plan
  variables {
    environment = "dev"
  }

  assert {
    condition     = local.prefijo == "duoc-plataforma-dev"
    error_message = "Prefijo mal generado en dev: ${local.prefijo}"
  }
  assert {
    condition     = local.region_activa == "us-east-1" && local.backends_count_efectivo == 2
    error_message = "dev debe usar us-east-1 y 2 backends por defecto."
  }
  assert {
    condition     = local.habilitar_ssh_efectivo == true && length(local.reglas_ssh_condicionales) == 1
    error_message = "dev debe habilitar regla SSH condicional."
  }
  assert {
    condition     = local.rds_skip_final_snapshot == true && local.rds_deletion_protection == false
    error_message = "RDS en dev sin conservar_datos debe omitir snapshot final y desactivar deletion_protection."
  }
}

run "ambiente_qa" {
  command = plan
  variables {
    environment = "qa"
    vpc_cidr    = "10.10.0.0/16"
  }

  assert {
    condition     = local.backends_count_efectivo == 3 && local.habilitar_ssh_efectivo == false
    error_message = "qa debe tener 3 backends y SSH deshabilitado."
  }
  assert {
    condition     = local.rds_skip_final_snapshot == false && local.backup_retention_days == 3
    error_message = "qa debe guardar snapshot final y retener 3 días de backup."
  }
}

run "ambiente_staging" {
  command = plan
  variables {
    environment = "staging"
    vpc_cidr    = "10.15.0.0/16"
  }

  assert {
    condition     = local.region_activa == "us-west-2" && local.cantidad_zonas_efectiva == 3
    error_message = "staging debe resolver región us-west-2 y 3 zonas por defecto."
  }
  assert {
    condition     = local.tipo_instancia_backend_efectivo == "t3.small" && local.backup_retention_days == 5
    error_message = "staging debe usar t3.small para backends y 5 días de retención."
  }
  assert {
    condition     = local.habilitar_ssh_efectivo == false && local.rds_skip_final_snapshot == false
    error_message = "staging debe deshabilitar SSH y conservar snapshot final."
  }
}

run "ambiente_prod" {
  command = plan
  variables {
    environment = "prod"
    vpc_cidr    = "10.20.0.0/16"
  }

  assert {
    condition     = local.backends_count_efectivo == 4 && local.cantidad_zonas_efectiva == 3
    error_message = "prod debe tener 4 backends y 3 zonas."
  }
  assert {
    condition     = local.rds_multi_az == true && local.rds_deletion_protection == true && local.backup_retention_days == 7
    error_message = "prod requiere Multi-AZ, deletion_protection y 7 días de backup."
  }
}

run "override_tamanos_region_y_politica" {
  command = plan
  variables {
    environment            = "dev"
    region                 = "us-west-2"
    tipo_instancia_web     = "t3.small"
    tipo_instancia_backend = "t3.medium"
    habilitar_ssh          = false
    puertos_publicos       = [80, 443]
  }

  assert {
    condition     = local.region_activa == "us-west-2"
    error_message = "Override de región no aplicado."
  }
  assert {
    condition     = local.tipo_instancia_web_efectivo == "t3.small" && local.tipo_instancia_backend_efectivo == "t3.medium"
    error_message = "Override de tamaños de instancia no aplicado."
  }
  assert {
    condition     = local.habilitar_ssh_efectivo == false && length(local.reglas_alb_publicas) == 2
    error_message = "Override de política de seguridad no aplicado."
  }
}

run "ambiente_invalido" {
  command = plan
  variables {
    environment = "sandbox"
  }
  expect_failures = [var.environment]
}

run "cidr_muy_pequeno" {
  command = plan
  variables {
    environment = "dev"
    vpc_cidr    = "10.0.0.0/24"
  }
  expect_failures = [var.vpc_cidr]
}

run "prod_con_instancia_micro" {
  command = plan
  variables {
    environment            = "prod"
    tipo_instancia_backend = "t3.micro"
  }
  expect_failures = [terraform_data.guardas_validacion]
}

run "staging_sin_subred_datos" {
  command = plan
  variables {
    environment        = "staging"
    crear_subred_datos = false
  }
  expect_failures = [terraform_data.guardas_validacion]
}
