variable "nombre" {
  description = "Nombre del Security Group"
  type        = string
}

variable "descripcion" {
  description = "Descripción del propósito del Security Group"
  type        = string
}

variable "vpc_id" {
  description = "ID de la VPC donde se creará el Security Group"
  type        = string
}

variable "reglas_ingress_cidr" {
  description = "Lista de reglas de entrada basadas en bloques CIDR"
  type = list(object({
    descripcion = string
    from_port   = number
    to_port     = number
    protocol    = string
    cidr_blocks = list(string)
  }))
  default = []
}

variable "reglas_ingress_sg" {
  description = "Lista de reglas de entrada referenciando otros Security Groups"
  type = list(object({
    descripcion     = string
    from_port       = number
    to_port         = number
    protocol        = string
    security_groups = list(string)
  }))
  default = []
}

variable "reglas_egress" {
  description = "Lista de reglas de salida (por defecto todo el tráfico saliente)"
  type = list(object({
    descripcion = string
    from_port   = number
    to_port     = number
    protocol    = string
    cidr_blocks = list(string)
  }))
  default = [
    {
      descripcion = "Trafico de salida permitido"
      from_port   = 0
      to_port     = 0
      protocol    = "-1"
      cidr_blocks = ["0.0.0.0/0"]
    }
  ]
}

variable "tags" {
  description = "Etiquetas adicionales para el Security Group"
  type        = map(string)
  default     = {}
}
