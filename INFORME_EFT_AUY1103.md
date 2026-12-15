# Informe Técnico — Evaluación Final Transversal (EFT)
## Infraestructura como Código I (`AUY1103`)

| Campo | Detalle |
|---|---|
| **Institución** | Duoc UC — Escuela de Informática y Telecomunicaciones |
| **Asignatura** | AUY1103 — Infraestructura como Código I |
| **Evaluación** | Evaluación Final Transversal (Ejecución Práctica — 40%) |
| **Estudiantes** | **Abraham Ravelo** y **Albert Ruiz** |
| **Docente** | Juan Carlos Aguirre Melo (`ju.aguirrem@profesor.duoc.cl`) |
| **Fecha** | 15 de diciembre de 2026 |
| **Repositorio GitHub** | `https://github.com/Chichu124/AUY1103-EFT-Terraform` *(repositorio individual de Abraham Ravelo con profesor agregado como colaborador)* |
| **Entorno Cloud** | AWS Academy Learner Lab — Cuenta `722042987000` (`us-east-1` / `us-west-2`) |
| **Versiones Utilizadas** | Terraform `v1.16.6` · AWS Provider `v6.75.0` · Módulo VPC `6.9.0` · AWS CLI `v2.38.3` |

---

## 1. Resumen Ejecutivo

En la presente Evaluación Final Transversal se evolucionó, modularizó, desplegó y verificó en vivo una arquitectura cloud multi-ambiente sobre **Amazon Web Services (AWS Academy Learner Lab)** utilizando **Terraform** como herramienta de Infraestructura como Código (IaC).

Partiendo de la base desarrollada en la Evaluación Parcial 3 (EP3), se cumplieron íntegramente el **Ítem I (Ejecución del Script e Incorporación de Nuevos Objetos)** y el **Ítem II (Modificación y Optimización del Script)**, cubriendo los **12 indicadores de evaluación (100%)**:

- Despliegue efectivo y verificado de **45 recursos** en el ambiente `dev` (`us-east-1`), con ambos Application Load Balancers respondiendo **HTTP 200 OK** (portal web corporativo HTML y API REST Docker en JSON) y base de datos **RDS MySQL 8.0** operativa en subredes privadas.
- Incorporación del nuevo módulo de almacenamiento **S3 (`./modules/almacenamiento`)** con cifrado AES256, Public Access Block, reglas de Lifecycle y política de denegación de tráfico sin TLS (`aws:SecureTransport = false`).
- Parametrización completa para **4 ambientes (`dev`, `qa`, `staging`, `prod`)** con tamaños de instancia configurables, despliegue multi-región (`us-east-1` y `us-west-2`) y políticas de seguridad dinámicas.
- Configuración y migración real hacia **Backend Remoto en S3 + State Locking en DynamoDB** (`bootstrap-backend/` + `terraform init -migrate-state`).
- Demostración real en vivo de **detección y corrección de drift** (`terraform plan -refresh-only` y remediación declarativa con `terraform apply`).
- Diagnóstico y resolución efectiva de incidentes reales del entorno Windows / AWS Academy (finales de línea `CRLF` en `user_data` y política organizacional SCP `s3:GetBucketObjectLockConfiguration`).

---

## 2. Arquitectura Implementada

```mermaid
flowchart TD
    User["Cliente / Navegador"] -->|HTTP:80| ALB_Web["ALB Web (duoc-plataforma-dev-web-alb)"]
    User -->|HTTP:80| ALB_API["ALB API (duoc-plataforma-dev-api-alb)"]

    subgraph VPC ["VPC 10.0.0.0/16 — Módulo Oficial terraform-aws-modules/vpc/aws 6.9.0"]
        subgraph Pub ["Subredes Públicas: 10.0.0.0/20 (us-east-1a) y 10.0.16.0/20 (us-east-1b)"]
            ALB_Web --> EC2_Web["EC2 Web Estático (i-039144f89896c7164 · t3.micro)"]
            ALB_API --> EC2_API1["EC2 Backend Docker 01 (i-0cc9580abaa5916b1 · t3.micro)"]
            ALB_API --> EC2_API2["EC2 Backend Docker 02 (i-004984d658bf1ea29 · t3.micro)"]
            NAT["NAT Gateway (condicional: activo solo en prod)"]
        end
        subgraph Data ["Subredes Privadas de Datos: 10.0.128.0/20 y 10.0.144.0/20"]
            RDS["RDS MySQL 8.0.46 (duoc-plataforma-dev-db · db.t3.micro)"]
        end
    end

    SG["Módulo ./modules/seguridad (5 Security Groups con for_each)"] -.-> ALB_Web & ALB_API & EC2_Web & EC2_API1 & EC2_API2 & RDS
    S3["Bucket S3 Artefactos (duoc-plataforma-dev-artefactos-722042987000-bcf089 · AES256 + TLS-Only)"]
    State["Backend Remoto S3 (duoc-plataforma-tfstate-722042987000) + DynamoDB Lock (duoc-plataforma-tfstate-lock)"]
```

### Inventario Real Desplegado en AWS (`dev` — Cuenta `722042987000`)

| Servicio AWS | Recurso / Identificador Real | Configuración | Estado |
|---|---|---|---|
| **VPC** | `vpc-04f049ce0b50bebd7` (`duoc-plataforma-dev-vpc`) | CIDR `10.0.0.0/16`, 2 AZs (`us-east-1a`, `us-east-1b`), IGW, 4 subredes | Activa |
| **Security Groups (5)** | `sg-0e24b68cbe6943d16`, `sg-00b713cd3e7b8469a`, `sg-0f43479cfb75b91f1`, `sg-0815989956bd54e2a`, `sg-03e9eb1e826579010` | Módulo `./modules/seguridad` con `for_each`, SSH restringido a `164.77.40.73/32` | Activos |
| **EC2 Web** | `i-039144f89896c7164` (`duoc-plataforma-dev-web-01`) | `t3.micro`, AL2023 (`ami-0590dd8431f7aba1d`), IMDSv2 obligatorio, Apache `httpd` | `running` |
| **EC2 Backends (2)** | `i-0cc9580abaa5916b1`, `i-004984d658bf1ea29` | `t3.micro` en `us-east-1a` y `us-east-1b`, API JSON + Docker, IMDSv2 obligatorio | `running` |
| **ALB Web** | `duoc-plataforma-dev-web-alb-444859666.us-east-1.elb.amazonaws.com` | Listener HTTP:80 → Target Group `duoc-plataforma-dev-web-tg` | `active` (200 OK) |
| **ALB API** | `duoc-plataforma-dev-api-alb-1794343503.us-east-1.elb.amazonaws.com` | Listener HTTP:80 → Target Group `duoc-plataforma-dev-api-tg` (2 réplicas) | `active` (200 OK) |
| **RDS MySQL** | `duoc-plataforma-dev-db.cqr3bltietdz.us-east-1.rds.amazonaws.com` | MySQL `8.0.46`, `db.t3.micro`, subredes privadas, `publicly_accessible = false` | `available` |
| **S3 Artefactos** | `duoc-plataforma-dev-artefactos-722042987000-bcf089` | AES256, Public Access Block total, Lifecycle 7 días, Bucket Policy TLS-only | Activo |
| **S3 Remote State** | `duoc-plataforma-tfstate-722042987000` | Versionado `Enabled`, AES256, Public Access Block (`env:/dev/auy1103/eft/terraform.tfstate`) | Activo |
| **DynamoDB Lock** | `duoc-plataforma-tfstate-lock` | `PAY_PER_REQUEST`, clave `LockID (S)` para bloqueo concurrente de estado | Activa |

---

## 3. Desarrollo del Ítem I — Ejecución del Script e Incorporación de Nuevos Objetos

### 3.1. Inicialización, Validación y Pruebas Unitarias (`IL2.1.1`)
Se clonó el repositorio desde GitHub, se verificaron las credenciales de AWS Academy (`aws sts get-caller-identity`), se inicializaron módulos y providers (`terraform init`), y se validó sintaxis, formato (`terraform fmt -check -recursive`), configuración (`terraform validate`) y pruebas automatizadas sin costo con `mock_provider` (`terraform test`: **9 passed, 0 failed**).

![Evidencia 03 — Validación y terraform test 9/9](./docs/evidencias/03_validacion_y_terraform_test.png)

### 3.2. Incorporación de Nuevos Objetos y Despliegue de `dev` (`IE3.1.1`)
Se incorporó el nuevo recurso corporativo de almacenamiento **Amazon S3** encapsulado en el módulo local `./modules/almacenamiento` (`storage.tf`), agregando:
- Cifrado del lado del servidor (`AES256` con `bucket_key_enabled = true`).
- Bloqueo total de acceso público (`aws_s3_bucket_public_access_block`).
- Regla de ciclo de vida (`aws_s3_bucket_lifecycle_configuration`) parametrizada por ambiente (7, 15, 30 y 90 días).
- Política de bucket generada con `data.aws_iam_policy_document` que deniega explícitamente cualquier solicitud sin cifrado TLS (`aws:SecureTransport = false`).

El despliegue completo del ambiente `dev` en el workspace `dev` aprovisionó los **45 recursos** sin errores y expuso los **15 outputs** adaptativos:

![Evidencia 04 — Despliegue dev y outputs](./docs/evidencias/04_despliegue_dev_y_outputs.png)

### 3.3. Verificación Funcional en Vivo de los Recursos Desplegados
Se validó el acceso HTTP a ambos balanceadores desde navegador real y mediante AWS CLI:

1. **Portal Corporativo Web (`http://duoc-plataforma-dev-web-alb-444859666.us-east-1.elb.amazonaws.com`):** respondió **HTTP 200 OK**, mostrando metadatos obtenidos vía IMDSv2 (`i-039144f89896c7164`, `t3.micro`, `us-east-1a`), ambiente `DEV`, región `us-east-1` y los integrantes **Abraham Ravelo y Albert Ruiz**.

![Evidencia 01 — Portal Corporativo Web en vivo](./docs/evidencias/01_alb_web_en_vivo.png)

2. **API Backend Docker (`http://duoc-plataforma-dev-api-alb-1794343503.us-east-1.elb.amazonaws.com`):** respondió **HTTP 200 OK** entregando JSON estructurado con `"status": "healthy"`, instancia `i-004984d658bf1ea29` en `us-east-1b`.

![Evidencia 02 — API Backend JSON en vivo](./docs/evidencias/02_alb_api_en_vivo.png)

3. **Verificación directa en AWS CLI (`EC2`, `ELBv2`, `RDS`, `S3`, `DynamoDB`):**

![Evidencia 08 — Inventario real en AWS CLI](./docs/evidencias/08_aws_recursos_verificados_cli.png)

---

## 4. Desarrollo del Ítem II — Modificación y Optimización del Script

Se implementaron todas las optimizaciones solicitadas para llevar el proyecto a una arquitectura reutilizable, parametrizable y multi-ambiente:

### 4.1. Cuatro Ambientes de Despliegue (`dev`, `qa`, `staging`, `prod`)
Mediante la matriz `local.matriz_ambientes` (`locals.tf`) y archivos dedicados `env/dev.tfvars`, `env/qa.tfvars`, `env/staging.tfvars` y `env/prod.tfvars`:

| Ambiente | Workspace | Región | AZs | Web | Backends | RDS | NAT | Multi-AZ | SSH | Recursos |
|---|---|---|---|---|---|---|---|---|---|---:|
| **`dev`** | `dev` | `us-east-1` | 2 | `t3.micro` | 2 × `t3.micro` | `db.t3.micro` | No | No | Sí (`/32`) | **45** |
| **`qa`** | `qa` | `us-east-1` | 2 | `t3.micro` | 3 × `t3.micro` | `db.t3.micro` | No | No | No | **47** |
| **`staging`** | `staging` | **`us-west-2`** | 3 | `t3.micro` | 3 × `t3.small` | `db.t3.micro` | No | No | No | **51** |
| **`prod`** | `prod` | `us-east-1` | 3 | `t3.small` | 4 × `t3.small` | `db.t3.small` | **Sí** | **Sí** | No | **63** |

### 4.2. Parametrización de Tamaños, Regiones y Políticas de Seguridad
- **Tamaños de instancia:** mapa `var.tamanos_instancia_por_ambiente` combinado con overrides explícitos (`var.tipo_instancia_web`, `var.tipo_instancia_backend`, `var.tipo_instancia_db`, `var.backends_count`) resueltos mediante `coalesce()` y validados con `regex()`.
- **Regiones:** mapa `var.regiones_por_ambiente` (`staging` en `us-west-2`, resto en `us-east-1`) + override directo `var.region`.
- **Políticas de seguridad:** mapa `var.politicas_seguridad_por_ambiente` (`habilitar_ssh`, `puertos_publicos`, `exigir_imdsv2`, `bloquear_acceso_publico_s3`, `forzar_tls_s3`, `proteccion_borrado_rds`) + overrides `var.habilitar_ssh`, `var.puertos_publicos` y `var.cidr_admin`.
- **Refactorización de Security Groups (`./modules/seguridad`) y ALBs (`alb.tf`):** se eliminó toda duplicación de código invocando `./modules/seguridad` mediante `for_each` para ALBs y EC2, y unificando ambos balanceadores y attachments con `for_each` + `flatten()`.

Se validaron los planes de `qa`, `staging` (`us-west-2`), `prod` y una demostración de parametrización en vivo (`-var "tipo_instancia_backend=t3.medium" -var "backends_count=4" -var "puertos_publicos=[80,443]"` → **53 recursos**):

![Evidencia 05 — Planes multi-ambiente y override en vivo](./docs/evidencias/05_multi_ambiente_y_override.png)

---

## 5. Cobertura Detallada de la Rúbrica de Evaluación (100%)

### 5.1. Backend Remoto S3 + State Locking DynamoDB (`IE2.3.1` — 10%)
Para garantizar integridad, versionado, cifrado en reposo y prevención de ejecuciones concurrentes del archivo de estado:
1. Se ejecutó el stack auxiliar `bootstrap-backend/`, creando el bucket S3 `duoc-plataforma-tfstate-722042987000` (versionado `Enabled`, cifrado `AES256`, Public Access Block), la tabla DynamoDB `duoc-plataforma-tfstate-lock` (`LockID`) y generando automáticamente `backend.hcl`.
2. Se activó `backend "s3" {}` en `backend.tf` y se migró el estado con `terraform init -migrate-state -force-copy "-backend-config=backend.hcl"`.
3. Se verificó la persistencia remota en S3 (`env:/dev/auy1103/eft/terraform.tfstate`, 157.579 bytes) y los **52 elementos** en `terraform state list`.

![Evidencia 06 — Backend Remoto S3 y DynamoDB](./docs/evidencias/06_backend_remoto_s3_dynamodb.png)

### 5.2. Detección y Corrección de Discrepancias / Drift (`IE2.3.2` — 10%)
Se simuló una modificación manual realizada fuera de Terraform sobre el Security Group del ALB web (`sg-0e24b68cbe6943d16`), agregando el tag `DriftManual = CambioExternoConsola` vía AWS CLI:
1. **Detección:** `terraform plan -refresh-only -var-file env/dev.tfvars` reportó inmediatamente `Note: Objects have changed outside of Terraform`, identificando `+ "DriftManual" = "CambioExternoConsola"` en `module.sg_alb["web"].aws_security_group.this`.
2. **Corrección declarativa:** `terraform apply -auto-approve -var-file env/dev.tfvars` eliminó la etiqueta no autorizada (`- "DriftManual" = "CambioExternoConsola" -> null`, `0 added, 1 changed, 0 destroyed`), restaurando la coherencia entre la nube real y el estado declarado.

![Evidencia 07 — Detección y corrección de drift](./docs/evidencias/07_drift_detection_y_correccion.png)

### 5.3. Modularidad, Registro Público y Data Sources (`IE3.1.2`, `IL4.1.1`, `IL4.1.2` — 25%)
- **Registro Público de Terraform (`IL4.1`):** Se seleccionó e integró el módulo oficial verificado **`terraform-aws-modules/vpc/aws` (`~> 6.0`, versión `6.9.0`)** por su madurez comunitaria, mantenimiento activo, compatibilidad con `hashicorp/aws v6`, y soporte nativo para subredes públicas, privadas, grupos de subredes RDS y NAT Gateways condicionales. Sus outputs (`vpc_id`, `public_subnets`, `database_subnet_group_name`, `nat_public_ips`) alimentan de forma limpia a los módulos de seguridad, cómputo, ALBs y RDS.
- **Módulos Locales Reutilizables:** `./modules/seguridad`, `./modules/servidor` y `./modules/almacenamiento`.
- **Data Sources (`data.tf` + módulo S3):** `aws_region`, `aws_caller_identity`, `aws_availability_zones`, `aws_ec2_instance_type_offerings`, `aws_ami` (con `postcondition` exigiendo arquitectura `x86_64`), `http` (`https://checkip.amazonaws.com` para restricción SSH automática `/32`) y `aws_iam_policy_document`.

### 5.4. Técnicas de Debugging y Correcciones Aplicadas (`IL3.3.1`, `IL3.3.2` — 15%)
Durante la preparación y despliegue real se diagnosticaron y resolvieron **4 problemas técnicos concretos**:

| # | Síntoma / Error Detectado | Causa Raíz Diagnosticada | Corrección Implementada y Validada |
|---|---|---|---|
| **1** | Posible fallo de arranque `cloud-init` (`/bin/bash^M: bad interpreter`) al clonar en Windows | `core.autocrlf` convirtió `user_data_*.sh.tftpl` a `CRLF` (`\r\n`) | Normalización a `LF`, creación de `.gitattributes` (`eol=lf`) y envoltura `replace(templatefile(...), "\r\n", "\n")` en `compute.tf`. Resultado: ambos ALBs **200 OK** al primer despliegue. |
| **2** | `403 AccessDenied` en `s3:GetBucketObjectLockConfiguration` al crear el bucket S3 | La SCP organizacional `p-11r60act` de AWS Academy Learner Lab bloquea explícitamente `GetBucketObjectLockConfiguration`, llamado por `aws_s3_bucket` en `aws v6.75.0` | Encapsulación de la creación base del bucket en `aws_cloudformation_stack` (`AWS::S3::Bucket`) dentro de `./modules/almacenamiento` y `bootstrap-backend/`, manteniendo versionado, AES256, Public Access Block, Lifecycle y política TLS en recursos nativos Terraform. |
| **3** | Error de lanzamiento EC2 al asignar `t3.micro` en `us-east-1e` | La zona `us-east-1e` no ofrece la familia `t3` | Filtrado dinámico mediante `data.aws_ec2_instance_type_offerings` + `contains()` + `slice(sort(...))`. |
| **4** | Fallo de `run "ambiente_qa"` al ejecutar `terraform test` desde el workspace `dev` | `terraform test` hereda el workspace activo y la `precondition` de integridad impide mezclar workspace `dev` con `var.environment = "qa"` | Ejecución de `terraform test` sobre workspace `default` (9/9 passed), preservando la guarda de seguridad contra despliegues cruzados accidentales. |

### 5.5. Uso Efectivo de Funciones Internas de Terraform (`IE5.2.1`, `IE5.2.2` — 15%)

| Categoría | Funciones Aplicadas | Propósito en el Código |
|---|---|---|
| **Cadenas** | `format`, `lower`, `upper`, `title`, `replace`, `trimspace`, `substr`, `join`, `chomp` | Prefijos normalizados, límite de 32 caracteres en ALB/TG (`substr`), normalización LF en `user_data`, limpieza de IP pública (`chomp`) y formato de tags |
| **Colecciones** | `merge`, `lookup`, `contains`, `keys`, `distinct`, `slice`, `sort`, `element`, `toset`, `length`, `try`, `coalesce`, `flatten` | Matriz de 4 ambientes, overrides con `coalesce()`, distribución multi-AZ (`element`), generación plana de attachments ALB (`flatten`), outputs seguros (`try`) |
| **Redes** | `cidrsubnet`, `cidrhost`, `cidrnetmask` | Cálculo automático de subredes públicas, privadas y de datos desde `var.vpc_cidr` y validación de prefijo `<= /20` |
| **Archivos y Codificación** | `templatefile`, `jsonencode` | Renderizado parametrizado de scripts `user_data`, plantilla CloudFormation S3 y exportación JSON de la política de seguridad activa |
| **Validación y Guardas** | `can`, `regex`, `tonumber`, `split`, `alltrue` | Reglas `validation` en `variables.tf` y `precondition`/`postcondition` en `network.tf` y `data.tf` |

### 5.6. Control del Ciclo de Vida Completo y Persistencia RDS (`IL2.1.2` — 8%)
El proyecto controla todas las fases del ciclo de vida (`init` → `validate` → `test` → `plan` → `apply` → `refresh-only` → `destroy`), incorporando:
- `lifecycle { create_before_destroy = true }` en Target Groups, Security Groups e instancias EC2.
- Guardas `precondition` (bloquea instancias `micro`/`nano` en `prod`, exige subred de datos en `staging`/`prod`, exige correspondencia workspace-ambiente) y `postcondition` (arquitectura `x86_64` en AMI).
- Persistencia declarativa de RDS MySQL mediante `conservar_datos` (genera snapshot final `duoc-plataforma-dev-final-3856ef` al destruir) y `snapshot_restauracion` para levantar una nueva instancia restaurada desde respaldo.
- Protocolo de desmantelamiento ordenado ejecutado y verificado al cierre de la evaluación para proteger el presupuesto de AWS Academy (`Destroy complete! Resources: 45 destroyed.`, con `0` instancias EC2, `0` ALBs, `0` RDS y `0` recursos en state):
  ```powershell
  terraform workspace select dev
  terraform destroy -var-file env/dev.tfvars -var "conservar_datos=false"
  ```

![Evidencia 09 — Desmantelamiento completo (terraform destroy — 45 recursos)](./docs/evidencias/09_destroy_y_limpieza_final.png)

---

## 6. Conclusiones

La evolución del portafolio Terraform demostró la capacidad de diseñar, modularizar, desplegar, auditar y mantener una infraestructura cloud completa en AWS bajo principios profesionales de Infraestructura como Código:

1. **Consistencia multi-ambiente:** Un único código declarativo permite gobernar `dev`, `qa`, `staging` (`us-west-2`) y `prod` sin duplicación, aplicando controles de seguridad y costos diferenciados.
2. **Integridad del estado:** La migración al backend remoto **S3 + DynamoDB** y la validación de **drift (`-refresh-only`)** aseguran trazabilidad y coherencia ante cambios manuales externos.
3. **Resiliencia operativa y debugging real:** La identificación y solución de las restricciones reales del entorno (finales de línea Windows `CRLF` y SCP `GetBucketObjectLockConfiguration` de AWS Academy) permitió completar un despliegue 100% funcional con ambos balanceadores respondiendo **200 OK**, base de datos MySQL operativa y pruebas unitarias 9/9 en verde.
