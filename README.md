# Evaluación Final Transversal (EFT) - Infraestructura como Código I (AUY1103)

**Institución:** Duoc UC - Escuela de Informática y Telecomunicaciones  
**Estudiantes:** Abraham Ravelo y Albert Ruiz  
**Plataforma Objetivo:** AWS Academy Learner Lab (`us-east-1` / `us-west-2`)  
**Ponderación:** 40%

---

## 1. Arquitectura y Mejoras respecto a Evaluación Parcial 3

Este repositorio evoluciona el proyecto base de la Evaluación Parcial 3 (EP3) para cumplir íntegramente los requisitos del **Ítem I** y **Ítem II** de la Evaluación Final Transversal:

1. **Cuatro Ambientes de Despliegue (`dev`, `qa`, `staging`, `prod`):** Matriz centralizada en `locals.tf` junto con archivos dedicados en `env/`.
2. **Parametrización de Tamaños de Instancia:** Control granular por ambiente y overrides explícitos para EC2 Web (`tipo_instancia_web`), EC2 Backends (`tipo_instancia_backend`), RDS (`tipo_instancia_db`) y cantidad de réplicas (`backends_count`).
3. **Parametrización de Regiones:** Mapa `regiones_por_ambiente` (`dev`/`qa`/`prod` en `us-east-1`, `staging` en `us-west-2`) con override directo mediante `var.region`.
4. **Parametrización de Políticas de Seguridad y Refactorización Modular:**
   - Nuevo módulo local `./modules/seguridad` invocado con `for_each` para eliminar duplicación entre los Security Groups de ALBs, EC2 y RDS.
   - Políticas gobernadas por ambiente (`habilitar_ssh`, `puertos_publicos`, `exigir_imdsv2`, `bloquear_acceso_publico_s3`, `forzar_tls_s3`, `proteccion_borrado_rds`).
5. **Nuevo Recurso S3 (`./modules/almacenamiento`):** Bucket S3 para artefactos y respaldos con cifrado AES256, versionado condicional, lifecycle de expiración, Public Access Block y política TLS-only (`data.aws_iam_policy_document`).
6. **Refactorización de Balanceadores (`alb.tf`):** Unificación de los dos ALBs (`web` y `api`), Target Groups, Listeners y Attachments mediante `for_each` y `flatten()`.
7. **Backend de Estado y Migración (`backend.tf` + `bootstrap-backend/`):** Configuración explícita de backend local por defecto para ejecución inmediata y stack `bootstrap-backend/` listo para aprovisionar S3 + DynamoDB Lock y migrar el estado con `terraform init -migrate-state`.

```mermaid
flowchart TD
    User["Cliente / Navegador"] -->|HTTP/HTTPS| ALB_Web["ALB Web (for_each)"]
    User -->|HTTP/HTTPS| ALB_API["ALB API (for_each)"]

    subgraph VPC ["VPC Corporativa (terraform-aws-modules/vpc/aws ~> 6.0)"]
        subgraph Pub ["Subredes Públicas (cidrsubnet + slice)"]
            ALB_Web --> EC2_Web["EC2 Sitio Estático (./modules/servidor)"]
            ALB_API --> EC2_API["EC2 Backends Docker (./modules/servidor)"]
            NAT["NAT Gateway (solo prod)"]
        end
        subgraph Data ["Subredes Privadas de Datos"]
            RDS["RDS MySQL 8.0 (Multi-AZ y Deletion Protection en prod)"]
        end
    end

    SG["Módulo ./modules/seguridad (for_each)"] -.-> ALB_Web & ALB_API & EC2_Web & EC2_API & RDS
    S3["Bucket S3 Artefactos (./modules/almacenamiento + TLS Policy)"]
    State["Backend Local / Remoto S3 + DynamoDB (bootstrap-backend/)"]
```

---

## 2. Matriz de los 4 Ambientes (`dev`, `qa`, `staging`, `prod`)

| Parámetro | `dev` | `qa` | `staging` | `prod` |
|---|---|---|---|---|
| **Región por defecto** | `us-east-1` | `us-east-1` | `us-west-2` | `us-east-1` |
| **CIDR VPC (tfvars)** | `10.0.0.0/16` | `10.10.0.0/16` | `10.15.0.0/16` | `10.20.0.0/16` |
| **Zonas de Disponibilidad** | 2 | 2 | 3 | 3 |
| **Instancia Web** | `t3.micro` | `t3.micro` | `t3.micro` | `t3.small` |
| **Instancias Backend Docker** | 2 (`t3.micro`) | 3 (`t3.micro`) | 3 (`t3.small`) | 4 (`t3.small`) |
| **Clase RDS MySQL** | `db.t3.micro` | `db.t3.micro` | `db.t3.micro` | `db.t3.small` |
| **NAT Gateway** | No | No | No | Sí (1) |
| **RDS Multi-AZ** | No | No | No | Sí |
| **Deletion Protection RDS** | No | No | No | Sí |
| **Retención Backups RDS** | 1 día | 3 días | 5 días | 7 días |
| **Snapshot Final RDS** | Según `conservar_datos` | Siempre | Siempre | Siempre |
| **SSH Puerto 22** | Habilitado (IP propia) | Deshabilitado | Deshabilitado | Deshabilitado |
| **Versionado S3 / Retención** | No / 7 días | Sí / 15 días | Sí / 30 días | Sí / 90 días |

---

## 3. Estructura del Proyecto

| Archivo / Carpeta | Descripción |
|---|---|
| `versions.tf` | Versión mínima de Terraform (`>= 1.9`) y providers (`aws ~> 6.0`, `random ~> 3.6`, `http ~> 3.4`) |
| `backend.tf` | Configuración de backend (`local` por defecto y `s3` documentado para migración) |
| `variables.tf` | Variables tipadas con validaciones (`regex`, `cidrhost`, `contains`, `split`, `tonumber`) |
| `locals.tf` | Matriz de los 4 ambientes, cálculo de subredes, políticas de seguridad y estructuras `for_each` |
| `data.tf` | Data sources de región, cuenta, AZs, ofertas EC2, AMI AL2023 (`postcondition`) e IP pública |
| `network.tf` | Guardas (`precondition`), módulo público `vpc` (`~> 6.0`) e invocación de `./modules/seguridad` |
| `alb.tf` | Balanceadores, Target Groups, Listeners y Attachments unificados con `for_each` |
| `compute.tf` | Instancias Web y Backend mediante `./modules/servidor` y `templatefile()` |
| `database.tf` | Instancia RDS MySQL 8.0 con persistencia mediante snapshot final y restauración |
| `storage.tf` | Bucket S3 condicional mediante `./modules/almacenamiento` |
| `outputs.tf` | Salidas adaptativas, resumen consolidado y política de seguridad activa en JSON |
| `env/*.tfvars` | Variables específicas para `dev`, `qa`, `staging` y `prod` |
| `modules/seguridad/` | Módulo local reutilizable de Security Groups con reglas dinámicas |
| `modules/servidor/` | Módulo local reutilizable de cómputo EC2 con IMDSv2 parametrizable |
| `modules/almacenamiento/` | Módulo local de bucket S3 con cifrado, versionado, lifecycle y política TLS |
| `bootstrap-backend/` | Stack auxiliar para crear bucket S3 + tabla DynamoDB de bloqueo remoto |
| `tests/ambientes.tftest.hcl` | Pruebas automatizadas sin costo con `mock_provider` para los 4 ambientes |
| `GUIA_CLASE_EFT.md` | Guía práctica paso a paso para ejecutar y validar la evaluación en laboratorio |

---

## 4. Funciones Built-in Utilizadas

| Categoría | Funciones | Uso Principal en el Proyecto |
|---|---|---|
| **Cadenas** | `format`, `lower`, `upper`, `title`, `replace`, `trimspace`, `substr`, `join`, `chomp` | Normalización de prefijos, truncado de nombres ALB/TG a 32 caracteres, tags y limpieza de IP |
| **Colecciones** | `merge`, `lookup`, `contains`, `keys`, `distinct`, `slice`, `sort`, `element`, `toset`, `length`, `try`, `coalesce`, `flatten` | Matriz multi-ambiente, overrides con `coalesce()`, selección de AZs, etiquetas y `for_each` de attachments |
| **Red** | `cidrsubnet`, `cidrhost`, `cidrnetmask` | Derivación dinámica de subredes y validación de CIDR VPC/admin |
| **Archivos y Codificación** | `templatefile`, `jsonencode` | Renderizado de `user_data` y exportación estructurada de políticas en outputs |
| **Tipos y Validación** | `can`, `regex`, `tonumber`, `split`, `alltrue` | Reglas `validation` en variables y `precondition` de políticas de producción |

---

## 5. Ejecución Rápida

```bash
# 1. Inicializar módulos y providers
terraform init

# 2. Formatear, validar y ejecutar pruebas unitarias sin costo
terraform fmt -check -recursive
terraform validate
terraform test

# 3. Seleccionar/crear workspace y desplegar dev
terraform workspace new dev || terraform workspace select dev
terraform plan  -var-file=env/dev.tfvars
terraform apply -var-file=env/dev.tfvars

# 4. Validar planes de qa, staging y prod en sus workspaces
terraform workspace new staging || terraform workspace select staging
terraform plan -var-file=env/staging.tfvars

# 5. Al finalizar en laboratorio, destruir recursos para cuidar el presupuesto
terraform workspace select dev
terraform destroy -var-file=env/dev.tfvars
```
