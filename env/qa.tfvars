environment             = "qa"
empresa                 = "duoc"
proyecto                = "plataforma"
integrantes             = ["abraham ravelo", "albert ruiz"]
region                  = "us-east-1"
vpc_cidr                = "10.10.0.0/16"
cantidad_zonas          = 2
crear_subred_datos      = true
conservar_datos         = true
snapshot_restauracion   = null
crear_bucket_artefactos = true
tipo_instancia_web      = "t3.micro"
tipo_instancia_backend  = "t3.micro"
tipo_instancia_db       = "db.t3.micro"
habilitar_ssh           = false
tags_extra              = { Asignatura = "AUY1103", Evaluacion = "EFT" }
