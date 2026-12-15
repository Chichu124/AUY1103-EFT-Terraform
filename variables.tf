# ==============================================================================
# VARIABLES DE ENTRADA - EVALUACIÓN FINAL TRANSVERSAL (AUY1103)
# ==============================================================================

variable "environment" {
  description = "Ambiente de despliegue de la infraestructura (dev, qa, staging, prod)"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "qa", "staging", "prod"], var.environment)
    error_message = "El valor de environment debe ser estrictamente 'dev', 'qa', 'staging' o 'prod'."
  }
}

variable "empresa" {
  description = "Identificador corto de la empresa (minúsculas, números y guiones)"
  type        = string
  default     = "duoc"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,15}$", var.empresa))
    error_message = "La empresa debe contener entre 3 y 16 caracteres alfanuméricos en minúsculas y comenzar con letra."
  }
}

variable "proyecto" {
  description = "Identificador corto del proyecto (minúsculas, números y guiones)"
  type        = string
  default     = "plataforma"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,15}$", var.proyecto))
    error_message = "El proyecto debe contener entre 3 y 16 caracteres alfanuméricos en minúsculas y comenzar con letra."
  }
}

variable "integrantes" {
  description = "Lista con los nombres del estudiante o equipo responsable"
  type        = list(string)
  default     = ["abraham ravelo", "albert ruiz"]

  validation {
    condition     = length(var.integrantes) >= 1
    error_message = "Debe especificar al menos un integrante."
  }
}

# ------------------------------------------------------------------------------
# Parametrización de Regiones (Ítem II)
# ------------------------------------------------------------------------------
variable "region" {
  description = "Región AWS explícita (si es null, se resuelve automáticamente según var.regiones_por_ambiente)"
  type        = string
  default     = null

  validation {
    condition     = var.region == null || can(regex("^[a-z]{2}-[a-z-]+-[0-9]$", var.region))
    error_message = "La región debe seguir el formato válido de AWS (ej. us-east-1, us-west-2)."
  }
}

variable "regiones_por_ambiente" {
  description = "Mapa parametrizado de región AWS asignada por cada ambiente"
  type        = map(string)
  default = {
    dev     = "us-east-1"
    qa      = "us-east-1"
    staging = "us-west-2"
    prod    = "us-east-1"
  }

  validation {
    condition = alltrue([
      for env in ["dev", "qa", "staging", "prod"] :
      contains(keys(var.regiones_por_ambiente), env) && can(regex("^[a-z]{2}-[a-z-]+-[0-9]$", var.regiones_por_ambiente[env]))
    ])
    error_message = "El mapa regiones_por_ambiente debe definir regiones AWS válidas para dev, qa, staging y prod."
  }
}

# ------------------------------------------------------------------------------
# Parametrización de Red y Zonas
# ------------------------------------------------------------------------------
variable "vpc_cidr" {
  description = "Bloque CIDR asignado a la VPC corporativa (máscara <= /20 para subdivisión de subredes)"
  type        = string
  default     = "10.0.0.0/16"

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0)) && try(tonumber(split("/", var.vpc_cidr)[1]) <= 20, false)
    error_message = "El bloque vpc_cidr debe ser una red IPv4 válida con prefijo <= /20 (ej. 10.0.0.0/16)."
  }
}

variable "cantidad_zonas" {
  description = "Cantidad de zonas de disponibilidad (si es null, se deriva del ambiente: 2 en dev/qa, 3 en staging/prod)"
  type        = number
  default     = null

  validation {
    condition     = var.cantidad_zonas == null || (var.cantidad_zonas >= 2 && var.cantidad_zonas <= 3)
    error_message = "La cantidad de zonas de disponibilidad debe ser 2 o 3."
  }
}

variable "crear_subred_datos" {
  description = "Bandera condicional para crear subredes privadas dedicadas e instancia RDS MySQL"
  type        = bool
  default     = true
}

# ------------------------------------------------------------------------------
# Parametrización de Tamaños de Instancia (Ítem II)
# ------------------------------------------------------------------------------
variable "tamanos_instancia_por_ambiente" {
  description = "Mapa de tamaños de instancia EC2 (web, backend) y RDS (db) por ambiente"
  type = map(object({
    web     = string
    backend = string
    db      = string
  }))
  default = {
    dev = {
      web     = "t3.micro"
      backend = "t3.micro"
      db      = "db.t3.micro"
    }
    qa = {
      web     = "t3.micro"
      backend = "t3.micro"
      db      = "db.t3.micro"
    }
    staging = {
      web     = "t3.micro"
      backend = "t3.small"
      db      = "db.t3.micro"
    }
    prod = {
      web     = "t3.small"
      backend = "t3.small"
      db      = "db.t3.small"
    }
  }
}

variable "tipo_instancia_web" {
  description = "Override opcional para el tamaño de instancia del servidor web estático"
  type        = string
  default     = null

  validation {
    condition     = var.tipo_instancia_web == null || can(regex("^t[23]\\.(nano|micro|small|medium|large)$", var.tipo_instancia_web))
    error_message = "El tipo de instancia web debe pertenecer a la familia t2/t3 (nano a large)."
  }
}

variable "tipo_instancia_backend" {
  description = "Override opcional para el tamaño de instancia de los servidores backend Docker"
  type        = string
  default     = null

  validation {
    condition     = var.tipo_instancia_backend == null || can(regex("^t[23]\\.(nano|micro|small|medium|large)$", var.tipo_instancia_backend))
    error_message = "El tipo de instancia backend debe pertenecer a la familia t2/t3 (nano a large)."
  }
}

variable "tipo_instancia_db" {
  description = "Override opcional para la clase de instancia RDS MySQL"
  type        = string
  default     = null

  validation {
    condition     = var.tipo_instancia_db == null || can(regex("^db\\.t[34]g?\\.(micro|small|medium|large)$", var.tipo_instancia_db))
    error_message = "La clase RDS debe seguir el formato db.t3.*/db.t4g.* (micro a large)."
  }
}

variable "backends_count" {
  description = "Override opcional del número de réplicas backend (si es null, usa matriz del ambiente)"
  type        = number
  default     = null

  validation {
    condition     = var.backends_count == null || (var.backends_count >= 1 && var.backends_count <= 8)
    error_message = "El número de backends debe estar entre 1 y 8."
  }
}

# ------------------------------------------------------------------------------
# Parametrización de Políticas de Seguridad (Ítem II)
# ------------------------------------------------------------------------------
variable "politicas_seguridad_por_ambiente" {
  description = "Políticas de seguridad parametrizadas por ambiente (SSH, puertos, S3 TLS, IMDSv2, protección RDS)"
  type = map(object({
    habilitar_ssh              = bool
    puertos_publicos           = list(number)
    cidrs_publicos             = list(string)
    bloquear_acceso_publico_s3 = bool
    forzar_tls_s3              = bool
    exigir_imdsv2              = bool
    proteccion_borrado_rds     = bool
  }))
  default = {
    dev = {
      habilitar_ssh              = true
      puertos_publicos           = [80]
      cidrs_publicos             = ["0.0.0.0/0"]
      bloquear_acceso_publico_s3 = true
      forzar_tls_s3              = true
      exigir_imdsv2              = true
      proteccion_borrado_rds     = false
    }
    qa = {
      habilitar_ssh              = false
      puertos_publicos           = [80]
      cidrs_publicos             = ["0.0.0.0/0"]
      bloquear_acceso_publico_s3 = true
      forzar_tls_s3              = true
      exigir_imdsv2              = true
      proteccion_borrado_rds     = false
    }
    staging = {
      habilitar_ssh              = false
      puertos_publicos           = [80]
      cidrs_publicos             = ["0.0.0.0/0"]
      bloquear_acceso_publico_s3 = true
      forzar_tls_s3              = true
      exigir_imdsv2              = true
      proteccion_borrado_rds     = false
    }
    prod = {
      habilitar_ssh              = false
      puertos_publicos           = [80]
      cidrs_publicos             = ["0.0.0.0/0"]
      bloquear_acceso_publico_s3 = true
      forzar_tls_s3              = true
      exigir_imdsv2              = true
      proteccion_borrado_rds     = true
    }
  }
}

variable "habilitar_ssh" {
  description = "Override opcional para habilitar o deshabilitar el puerto SSH 22 en instancias EC2"
  type        = bool
  default     = null
}

variable "puertos_publicos" {
  description = "Override opcional de puertos TCP públicos expuestos en los ALBs"
  type        = list(number)
  default     = null
}

variable "cidr_admin" {
  description = "CIDR administrativo explícito para SSH (si es null y SSH está activo, se detecta la IP pública actual)"
  type        = string
  default     = null

  validation {
    condition     = var.cidr_admin == null || can(cidrhost(var.cidr_admin, 0))
    error_message = "cidr_admin debe ser una dirección o bloque CIDR IPv4 válido (ej. 203.0.113.10/32)."
  }
}

# ------------------------------------------------------------------------------
# Persistencia RDS, Almacenamiento S3, IAM y Etiquetas
# ------------------------------------------------------------------------------
variable "conservar_datos" {
  description = "Bandera para generar snapshot final en dev al ejecutar terraform destroy"
  type        = bool
  default     = false
}

variable "snapshot_restauracion" {
  description = "Identificador del snapshot final desde el que se restaurará RDS (null para BD nueva)"
  type        = string
  default     = null
}

variable "crear_bucket_artefactos" {
  description = "Bandera condicional para aprovisionar el bucket S3 de artefactos y respaldos"
  type        = bool
  default     = true
}

variable "usar_lab_instance_profile" {
  description = "Asocia el perfil IAM existente 'LabInstanceProfile' del Learner Lab"
  type        = bool
  default     = true
}

variable "tags_extra" {
  description = "Mapa de etiquetas personalizadas adicionales"
  type        = map(string)
  default     = {}
}
