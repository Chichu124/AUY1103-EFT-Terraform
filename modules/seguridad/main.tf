# ==============================================================================
# MÓDULO LOCAL: ./modules/seguridad
# Encapsula la creación estandarizada de Security Groups y sus reglas
# ==============================================================================

resource "aws_security_group" "this" {
  name        = var.nombre
  description = var.descripcion
  vpc_id      = var.vpc_id

  revoke_rules_on_delete = true

  dynamic "ingress" {
    for_each = var.reglas_ingress_cidr
    content {
      description = ingress.value.descripcion
      from_port   = ingress.value.from_port
      to_port     = ingress.value.to_port
      protocol    = ingress.value.protocol
      cidr_blocks = ingress.value.cidr_blocks
    }
  }

  dynamic "ingress" {
    for_each = var.reglas_ingress_sg
    content {
      description     = ingress.value.descripcion
      from_port       = ingress.value.from_port
      to_port         = ingress.value.to_port
      protocol        = ingress.value.protocol
      security_groups = ingress.value.security_groups
    }
  }

  dynamic "egress" {
    for_each = var.reglas_egress
    content {
      description = egress.value.descripcion
      from_port   = egress.value.from_port
      to_port     = egress.value.to_port
      protocol    = egress.value.protocol
      cidr_blocks = egress.value.cidr_blocks
    }
  }

  lifecycle {
    create_before_destroy = true
  }

  tags = merge(
    var.tags,
    {
      Name = var.nombre
    }
  )
}
