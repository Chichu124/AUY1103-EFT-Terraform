# ==============================================================================
# BASE DE DATOS RDS MYSQL PERSISTENTE - EFT (AUY1103)
# ==============================================================================

resource "random_password" "db" {
  length  = 16
  special = false
}

resource "random_id" "snapshot" {
  byte_length = 3
}

resource "aws_db_instance" "this" {
  count = var.crear_subred_datos ? 1 : 0

  identifier        = "${local.prefijo}-db"
  engine            = "mysql"
  engine_version    = "8.0"
  instance_class    = local.tipo_instancia_db_efectivo
  allocated_storage = 20
  storage_type      = "gp2"

  # Si se restaura desde un snapshot no se especifican db_name ni username
  db_name  = var.snapshot_restauracion == null ? "appdb" : null
  username = var.snapshot_restauracion == null ? "admin" : null
  password = random_password.db.result

  db_subnet_group_name   = module.vpc.database_subnet_group_name
  vpc_security_group_ids = [module.sg_rds[0].id]
  publicly_accessible    = false
  apply_immediately      = true

  # Parametrización por ambiente y políticas de seguridad
  multi_az                = local.rds_multi_az
  deletion_protection     = local.rds_deletion_protection
  backup_retention_period = local.backup_retention_days

  # Persistencia con snapshot final y restauración declarativa
  snapshot_identifier       = var.snapshot_restauracion
  skip_final_snapshot       = local.rds_skip_final_snapshot
  final_snapshot_identifier = "${local.prefijo}-final-${random_id.snapshot.hex}"
  copy_tags_to_snapshot     = true

  tags = merge(
    local.tags_comunes,
    {
      Name = "${local.prefijo}-db"
      Rol  = "BaseDatosMySQL"
    }
  )

  depends_on = [terraform_data.guardas_validacion]
}
