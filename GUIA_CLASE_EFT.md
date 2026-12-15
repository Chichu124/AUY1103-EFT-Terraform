# Guía Rápida para la Evaluación en Clase (EFT AUY1103)

Esta guía resume los comandos exactos alineados con cada indicador de la rúbrica para ejecutar el proyecto durante las 5 horas en laboratorio con AWS Academy Learner Lab.

---

## Paso 0: Credenciales de AWS Academy Learner Lab

1. Inicia el laboratorio en **AWS Academy** y espera que el indicador esté en verde.
2. Abre **AWS Details** -> **AWS CLI -> Show** y copia las credenciales temporales (`aws_access_key_id`, `aws_secret_access_key`, `aws_session_token`).
3. Pégalas en `~/.aws/credentials` (o en Windows `C:\Users\<usuario>\.aws\credentials`) o expórtalas en la terminal:
   ```powershell
   $env:AWS_ACCESS_KEY_ID="..."
   $env:AWS_SECRET_ACCESS_KEY="..."
   $env:AWS_SESSION_TOKEN="..."
   $env:AWS_DEFAULT_REGION="us-east-1"
   aws sts get-caller-identity
   ```

---

## Paso 1: Clonar e Inicializar (IL2.1.1 / IL4.1)

```bash
git clone <URL_DEL_REPOSITORIO>
cd AUY1103-EFT-Terraform
terraform init
terraform fmt -check -recursive
terraform validate
terraform test
```

---

## Paso 2: Despliegue por Workspace y Ambiente (Ítem I y II)

> El proyecto incluye una `precondition` que exige que el workspace coincida con `var.environment` (o sea `default`).

```bash
# Ambiente DEV (us-east-1)
terraform workspace new dev
terraform plan  -var-file=env/dev.tfvars -out=dev.tfplan
terraform apply dev.tfplan

# Verificar salidas
terraform output
terraform output -raw bd_password
```

Para demostrar los otros ambientes (`qa`, `staging` en `us-west-2` y `prod`) mediante `plan` sin incurrir en costos extra:

```bash
terraform workspace new qa
terraform plan -var-file=env/qa.tfvars

terraform workspace new staging
terraform plan -var-file=env/staging.tfvars

terraform workspace new prod
terraform plan -var-file=env/prod.tfvars
```

---

## Paso 3: Demostrar Parametrización en Vivo (Ítem II)

Puedes modificar variables en línea con `-var` o editando `env/*.tfvars`:

1. **Cambiar tamaño de instancias:**
   ```bash
   terraform plan -var-file=env/staging.tfvars -var="tipo_instancia_backend=t3.medium" -var="backends_count=4"
   ```
2. **Cambiar región de despliegue:**
   ```bash
   terraform plan -var-file=env/dev.tfvars -var="region=us-west-2"
   ```
3. **Cambiar política de seguridad (cerrar SSH y abrir puertos 80/443):**
   ```bash
   terraform plan -var-file=env/dev.tfvars -var="habilitar_ssh=false" -var="puertos_publicos=[80,443]"
   ```

---

## Paso 4: Backend Remoto S3 + State Locking (IE2.3.1 - 10%)

Si necesitas demostrar almacenamiento remoto del estado en S3 + DynamoDB:

```bash
# 1. Crear el bucket S3 y la tabla DynamoDB (genera ../backend.hcl automáticamente)
cd bootstrap-backend
terraform init
terraform apply -auto-approve
cd ..

# 2. En backend.tf, comenta `backend "local"` y descomenta `backend "s3" {}`
# 3. Migrar el estado existente hacia S3:
terraform init -migrate-state -backend-config=backend.hcl
```

---

## Paso 5: Detección y Corrección de Discrepancias / Debugging (IE2.3.2 y IL3.3)

- **Detectar drift manual hecho desde la Consola AWS:**
  ```bash
  terraform plan -refresh-only -var-file=env/dev.tfvars
  ```
- **Sincronizar estado con realidad o revertir drift:**
  ```bash
  # Aceptar cambio externo en el state:
  terraform apply -refresh-only -var-file=env/dev.tfvars
  # O revertir infraestructura a lo declarado en el código:
  terraform apply -var-file=env/dev.tfvars
  ```
- **Inspección de estado y logs de depuración:**
  ```bash
  terraform state list
  terraform state show 'module.sg_alb["web"].aws_security_group.this'
  # Activar logs detallados en PowerShell:
  $env:TF_LOG="INFO"
  ```
- **Reemplazo forzado de una instancia si falla user_data:**
  ```bash
  terraform apply -var-file=env/dev.tfvars -replace='module.servidor_estatico.aws_instance.this[0]'
  ```

---

## Paso 6: Persistencia de RDS y Limpieza Final (IL2.1.2)

```bash
# 1. Destruir conservando snapshot final de la base de datos:
terraform workspace select dev
terraform destroy -var-file=env/dev.tfvars -var="conservar_datos=true"

# 2. Restaurar desde el snapshot obtenido (ver output bd_snapshot_final):
terraform apply -var-file=env/dev.tfvars -var="snapshot_restauracion=<NOMBRE_SNAPSHOT>"

# 3. Limpieza final total al terminar el examen:
terraform destroy -var-file=env/dev.tfvars -var="conservar_datos=false"
```
