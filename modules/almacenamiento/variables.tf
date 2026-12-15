variable "nombre_bucket" {
  description = "Nombre globalmente único del bucket S3"
  type        = string
}

variable "force_destroy" {
  description = "Permite destruir el bucket aunque contenga objetos (deshabilitado en prod)"
  type        = bool
  default     = true
}

variable "habilitar_versionado" {
  description = "Habilita el versionado de objetos en el bucket S3"
  type        = bool
  default     = true
}

variable "bloquear_acceso_publico" {
  description = "Aplica bloqueo total de acceso público en S3 (Public Access Block)"
  type        = bool
  default     = true
}

variable "forzar_tls" {
  description = "Adjunta política de bucket que deniega solicitudes HTTP sin cifrado TLS"
  type        = bool
  default     = true
}

variable "dias_retencion" {
  description = "Días de retención antes de expirar objetos en S3"
  type        = number
  default     = 30
}

variable "tags" {
  description = "Etiquetas adicionales para el bucket S3"
  type        = map(string)
  default     = {}
}
