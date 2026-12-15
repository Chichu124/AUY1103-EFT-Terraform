# ==============================================================================
# DATA SOURCES - EVALUACIÓN FINAL TRANSVERSAL (AUY1103)
# ==============================================================================

data "aws_region" "actual" {}

data "aws_caller_identity" "actual" {}

# Zonas de disponibilidad activas en la región seleccionada
data "aws_availability_zones" "available" {
  state = "available"
  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

# Validación de disponibilidad del tipo de instancia elegido por AZ (ej. us-east-1e no soporta t3)
data "aws_ec2_instance_type_offerings" "ec2" {
  location_type = "availability-zone"
  filter {
    name   = "instance-type"
    values = local.tipos_instancia_ec2_unicos
  }
}

# Imagen AMI oficial más reciente de Amazon Linux 2023 en la región activa
data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }

  lifecycle {
    postcondition {
      condition     = self.architecture == "x86_64"
      error_message = "Postcondition fallida: La imagen AMI seleccionada debe ser de arquitectura x86_64."
    }
  }
}

# IP pública del estudiante (solo se consulta si SSH está habilitado y no se pasó cidr_admin)
data "http" "ip_estudiante" {
  count = local.habilitar_ssh_efectivo && var.cidr_admin == null ? 1 : 0
  url   = "https://checkip.amazonaws.com"
}
