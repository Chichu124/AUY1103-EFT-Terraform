# Evaluación Final Transversal (EFT) — Infraestructura como Código I (AUY1103)

**Institución:** Duoc UC — Escuela de Informática y Telecomunicaciones  
**Repositorio Individual:** Abraham Ravelo (`https://github.com/Chichu124/AUY1103-EFT-Terraform`)  
**Evaluación EFT realizada junto a:** Albert Ruiz  
**Docente Colaborador:** Juan Carlos Aguirre Melo (`ju.aguirrem@profesor.duoc.cl`)  
**Plataforma Objetivo:** AWS Academy Learner Lab (Cuenta `722042987000`, regiones `us-east-1` y `us-west-2`)  
**Informe Técnico Completo:** [INFORME_EFT_AUY1103.md](./INFORME_EFT_AUY1103.md) · **Guía de Laboratorio:** [GUIA_CLASE_EFT.md](./GUIA_CLASE_EFT.md)

---

## 1. Arquitectura y Evolución respecto a la Evaluación Parcial 3

Este repositorio evoluciona el proyecto base de la Evaluación Parcial 3 (EP3) para cumplir íntegramente el **Ítem I**, el **Ítem II** y los **12 indicadores de la rúbrica (100%)** de la Evaluación Final Transversal:

1. **Cuatro Ambientes de Despliegue (`dev`, `qa`, `staging`, `prod`):** Matriz centralizada en `locals.tf` junto con archivos dedicados en `env/*.tfvars` y workspaces aislados.
2. **Parametrización de Tamaños de Instancia:** Control por ambiente y overrides en línea para EC2 Web (`tipo_instancia_web`), EC2 Backends (`tipo_instancia_backend`), RDS (`tipo_instancia_db`) y réplicas (`backends_count`).
3. **Parametrización Multi-Región:** Mapa `regiones_por_ambiente` (`dev`/`qa`/`prod` en `us-east-1`, `staging` en `us-west-2`) con override directo vía `var.region`.
4. **Políticas de Seguridad Parametrizadas y Refactorización Modular:**
   - Módulo local `./modules/seguridad` invocado con `for_each` para unificar los 5 Security Groups (ALBs, EC2 y RDS).
   - Políticas gobernadas por ambiente (`habilitar_ssh`, `puertos_publicos`, `exigir_imdsv2`, `bloquear_acceso_publico_s3`, `forzar_tls_s3`, `proteccion_borrado_rds`).
5. **Nuevo Recurso Incorporado — Almacenamiento S3 (`./modules/almacenamiento`):** Bucket S3 de artefactos y respaldos con cifrado AES256, versionado condicional, lifecycle de expiración, Public Access Block y política TLS-only (`data.aws_iam_policy_document`). Compatible con la SCP organizacional de AWS Academy Learner Lab.
6. **Refactorización de Balanceadores (`alb.tf`):** Unificación de los ALBs (`web` y `api`), Target Groups, Listeners y Attachments usando `for_each` y `flatten()`.
7. **Backend Remoto S3 + State Locking DynamoDB (`backend.tf` + `bootstrap-backend/`):** Migrado y validado en AWS (`duoc-plataforma-tfstate-722042987000` + `duoc-plataforma-tfstate-lock`).
8. **Pruebas Automatizadas sin Costo (`tests/ambientes.tftest.hcl`):** 9 pruebas de contrato y validaciones negativas usando `mock_provider`.

```mermaid
flowchart TD
    User["Cliente / Navegador"] -->|HTTP:80| ALB_Web["ALB Web (for_each)"]
    User -->|HTTP:80| ALB_API["ALB API (for_each)"]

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
    State["Backend Remoto S3 + DynamoDB Lock (bootstrap-backend/)"]
```

---

## 2. Matriz de los 4 Ambientes (`dev`, `qa`, `staging`, `prod`)

| Parámetro | `dev` (Desplegado) | `qa` (Plan) | `staging` (Plan) | `prod` (Plan) |
|---|---|---|---|---|
| **Recursos en Plan** | **45** | **47** | **51** | **63** |
| **Región por defecto** | `us-east-1` | `us-east-1` | `us-west-2` | `us-east-1` |
| **CIDR VPC (`tfvars`)** | `10.0.0.0/16` | `10.10.0.0/16` | `10.15.0.0/16` | `10.20.0.0/16` |
| **Zonas de Disponibilidad** | 2 | 2 | 3 | 3 |
| **Instancia Web** | `t3.micro` | `t3.micro` | `t3.micro` | `t3.small` |
| **Instancias Backend Docker** | 2 (`t3.micro`) | 3 (`t3.micro`) | 3 (`t3.small`) | 4 (`t3.small`) |
| **Clase RDS MySQL 8.0** | `db.t3.micro` | `db.t3.micro` | `db.t3.micro` | `db.t3.small` |
| **NAT Gateway** | No | No | No | Sí (1) |
| **RDS Multi-AZ / Deletion Protection** | No / No | No / No | No / No | Sí / Sí |
| **Retención Backups RDS** | 1 día | 3 días | 5 días | 7 días |
| **Snapshot Final RDS** | Según `conservar_datos` | Siempre | Siempre | Siempre |
| **SSH Puerto 22** | Habilitado (IP propia `/32`) | Deshabilitado | Deshabilitado | Deshabilitado |
| **Versionado S3 / Lifecycle** | Suspendido / 7 días | Enabled / 15 días | Enabled / 30 días | Enabled / 90 días |

---

## 3. Evidencias y Capturas de Despliegue Real (AWS Academy)

### 3.1. Validación, Formato y Pruebas Unitarias (`terraform test` — 9/9)
![Validación y pruebas unitarias Terraform](./docs/evidencias/03_validacion_y_terraform_test.png)

### 3.2. Despliegue de `dev` (45 recursos) y Outputs Reales
![Despliegue de dev y outputs](./docs/evidencias/04_despliegue_dev_y_outputs.png)

### 3.3. Portal Web Estático en Vivo (`url_alb_web` — HTTP 200 OK)
![Portal Corporativo Duoc en vivo](./docs/evidencias/01_alb_web_en_vivo.png)

### 3.4. API Backend Docker en Vivo (`url_alb_api` — HTTP 200 OK)
![API Backend JSON en vivo](./docs/evidencias/02_alb_api_en_vivo.png)

### 3.5. Verificación Real de Recursos en AWS CLI (Cuenta `722042987000`)
![Inventario real de recursos en AWS](./docs/evidencias/08_aws_recursos_verificados_cli.png)

### 3.6. Planes Multi-Ambiente (`qa`, `staging` en `us-west-2`, `prod`) y Override en Vivo
![Planes multi-ambiente y parametrización en vivo](./docs/evidencias/05_multi_ambiente_y_override.png)

### 3.7. Backend Remoto S3 + State Locking DynamoDB (`IE2.3.1`)
![Migración a backend remoto S3 y DynamoDB](./docs/evidencias/06_backend_remoto_s3_dynamodb.png)

### 3.8. Detección y Remediación Declarativa de Discrepancias / Drift (`IE2.3.2`)
![Detección y corrección de drift con refresh-only](./docs/evidencias/07_drift_detection_y_correccion.png)

### 3.9. Desmantelamiento Completo y Limpieza Final (`IL2.1.2` — `terraform destroy`)
![Desmantelamiento completo de los 45 recursos en AWS](./docs/evidencias/09_destroy_y_limpieza_final.png)

---

## 4. Hallazgos de Debugging Resueltos en Laboratorio (`IL3.3`)

1. **Saltos de línea `CRLF` en `user_data` (Windows → Amazon Linux 2023):** Al clonar en Windows, los templates `.sh.tftpl` adquirían `\r\n`, lo que impedía ejecutar `#!/bin/bash` en `cloud-init`. Se corrigió agregando `.gitattributes` (`eol=lf`) y normalizando con `replace(templatefile(...), "\r\n", "\n")` en `compute.tf`.
2. **Restricción SCP en AWS Academy (`s3:GetBucketObjectLockConfiguration` — 403 AccessDenied):** La SCP organizacional `p-11r60act` del Learner Lab deniega explícitamente `GetBucketObjectLockConfiguration`, llamada ejecutada automáticamente por `aws_s3_bucket` en `hashicorp/aws v6.75.0`. Se encapsuló la creación base del bucket mediante `aws_cloudformation_stack` (`AWS::S3::Bucket`) dentro de `./modules/almacenamiento` y `bootstrap-backend/`, manteniendo el versionado, cifrado AES256, Public Access Block, Lifecycle y política TLS-only en recursos nativos de Terraform.
3. **Disponibilidad de tipos `t3` por AZ:** `us-east-1e` no ofrece instancias `t3.micro`; se filtran dinámicamente las AZs válidas con `data.aws_ec2_instance_type_offerings`.

---

## 5. Estructura del Proyecto

| Archivo / Carpeta | Descripción |
|---|---|
| `versions.tf` | Terraform `>= 1.9` y providers (`aws ~> 6.0`, `random ~> 3.6`, `http ~> 3.4`) |
| `backend.tf` | Backend de estado (`s3` activo con `backend.hcl` + `local` documentado) |
| `variables.tf` | Variables tipadas con reglas `validation` (`regex`, `cidrhost`, `contains`, `split`, `tonumber`) |
| `locals.tf` | Matriz de 4 ambientes, cálculo de subredes, políticas de seguridad y estructuras `for_each` |
| `data.tf` | Data sources de región, cuenta, AZs, ofertas EC2, AMI AL2023 (`postcondition`) e IP pública |
| `network.tf` | Guardas (`precondition`), módulo público `vpc` (`~> 6.0`) e invocación de `./modules/seguridad` |
| `alb.tf` | Balanceadores, Target Groups, Listeners y Attachments unificados con `for_each` |
| `compute.tf` | Instancias Web y Backend mediante `./modules/servidor`, `templatefile()` y normalización LF |
| `database.tf` | Instancia RDS MySQL 8.0 con persistencia mediante snapshot final y restauración |
| `storage.tf` | Bucket S3 condicional mediante `./modules/almacenamiento` |
| `outputs.tf` | 15 salidas adaptativas, resumen consolidado y política de seguridad en JSON |
| `env/*.tfvars` | Variables específicas para `dev`, `qa`, `staging` y `prod` |
| `modules/seguridad/` | Módulo local reutilizable de Security Groups con reglas dinámicas |
| `modules/servidor/` | Módulo local reutilizable de cómputo EC2 con IMDSv2 parametrizable |
| `modules/almacenamiento/` | Módulo local de bucket S3 compatible con SCP Learner Lab (cifrado, lifecycle, TLS) |
| `bootstrap-backend/` | Stack auxiliar que crea el bucket S3 de estado + tabla DynamoDB de bloqueo |
| `tests/ambientes.tftest.hcl` | 9 pruebas automatizadas sin costo con `mock_provider` |
| `docs/evidencias/` | Capturas de pantalla reales del despliegue, endpoints web/API y pruebas de rúbrica |
| `INFORME_EFT_AUY1103.md` | Informe técnico formal de la Evaluación Final Transversal (Abraham Ravelo y Albert Ruiz) |

---

## 6. Ejecución Rápida

```powershell
# 1. Inicializar backend remoto (previo bootstrap-backend) o local
terraform init -backend-config="backend.hcl"

# 2. Formatear, validar y ejecutar pruebas unitarias (en workspace default)
terraform fmt -check -recursive
terraform validate
terraform workspace select default
terraform test

# 3. Seleccionar workspace dev y desplegar
terraform workspace select dev
terraform plan  -var-file env/dev.tfvars -out dev.tfplan
terraform apply dev.tfplan
terraform output

# 4. Validar planes de qa, staging (us-west-2) y prod
terraform workspace select staging
terraform plan -var-file env/staging.tfvars

# 5. Limpieza total al finalizar en laboratorio
terraform workspace select dev
terraform destroy -var-file env/dev.tfvars -var "conservar_datos=false"
```
