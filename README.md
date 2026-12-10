# Plataforma de pedidos para restaurantes — Terraform

Infraestructura como código de la arquitectura del diagrama **“Diagrama de arquitectura en AWS por capas”**:

| Capa | Recursos |
|---|---|
| 1 · Acceso y borde | Route 53, CloudFront + WAF, S3 (frontend con OAC), Cognito, ACM (us-east-1) |
| 2 · Aplicación (VPC) | ALB interno (VPC Origin), ECS Fargate con Auto Scaling 2–20, SQS + DLQ, Lambda de inventario, Lambda de cierre, ElastiCache |
| 3 · Datos (VPC) | RDS Proxy, RDS PostgreSQL Multi-AZ, AWS Backup (35 días) |
| 4 · Seguridad y gobierno | IAM, Secrets Manager, KMS, GuardDuty, CloudTrail + S3 |
| 5 · Operación y entrega | ECR, CloudWatch (logs, métricas, alarmas, X-Ray), SNS, CloudWatch Synthetics (opcional) |

La región principal es **us-east-1 (N. Virginia)**. CloudFront, WAF y su certificado también se gestionan en **us-east-1**.

## Requisitos

- Terraform >= 1.6
- AWS CLI con credenciales para la cuenta destino
- Python 3.12 (para empaquetar las Lambdas)
- Docker (solo si vas a construir la imagen de la API)

## Puesta en marcha

```bash
cd terraform-aws-pedidos
cp terraform.tfvars.demo terraform.tfvars      # perfil demo (económico)
# Para el perfil completo del diagrama: cp terraform.tfvars.example terraform.tfvars

# 1) Dependencias de las Lambdas (pg8000) dentro de cada función
./scripts/build_lambdas.sh          # Windows: .\scripts\build_lambdas.ps1

# 2) Infraestructura
terraform init
terraform plan -out tfplan
terraform apply tfplan
```

Al terminar, `terraform output app_url` muestra la URL pública.

### Publicar el frontend

```bash
aws s3 sync ../frontend/dist s3://$(terraform output -raw frontend_bucket) --delete
aws cloudfront create-invalidation \
  --distribution-id $(terraform output -raw cloudfront_distribution_id) \
  --paths "/*"
```

### Publicar la imagen real de la API

```bash
aws ecr get-login-password --region us-east-1 \
  | docker login --username AWS --password-stdin $(terraform output -raw ecr_repository_url)

docker build -t $(terraform output -raw ecr_repository_url):latest ../app
docker push $(terraform output -raw ecr_repository_url):latest
```

Luego actualiza en `terraform.tfvars`:

```hcl
container_image   = "<ecr_repository_url>:latest"
container_command = []
health_check_path = "/api/health"
```

y aplica de nuevo. El servicio ECS hace un **rolling deployment** con mínimo 100 % de tareas sanas (sin caída).

## Variables principales

| Variable | Default | Descripción |
|---|---|---|
| `project` / `environment` | `pedidos` / `dev` | Prefijo de nombres y entorno |
| `aws_region` | `us-east-1` | Región principal |
| `azs` | `us-east-1a`, `us-east-1b` | Zonas de disponibilidad |
| `domain_name` / `hosted_zone_id` | vacío | Dominio propio y hosted zone (opcional) |
| `container_image` | imagen Python de prueba | Imagen de la API |
| `container_port` / `health_check_path` | `8080` / `/` | Puerto y health check (para la app real: `/api/health`) |
| `task_cpu` / `task_memory` | `512` / `1024` | Tamaño de la tarea Fargate |
| `min_capacity` / `max_capacity` | `2` / `20` | Auto Scaling de ECS |
| `db_instance_class` | `db.t4g.medium` | Clase de RDS |
| `redis_node_type` | `cache.t4g.small` | Nodo de ElastiCache |
| `alert_email` | vacío | Suscripción de SNS (requiere confirmar el correo) |
| `enable_canary` | `false` | Activa CloudWatch Synthetics |
| `enable_guardduty` | `true` | Activa GuardDuty |

## Perfiles de despliegue

| Perfil | Archivo | NAT | RDS | Redis | ECS | Costo/mes | 5–6 h |
|---|---|---|---|---|---|---|---|
| **Demo** | `terraform.tfvars.demo` | 1 | Single-AZ `db.t4g.small`, 20 GB | 1 × `cache.t4g.micro` | 1 tarea | ≈ 170–190 | ≈ 2.5–3.5 |
| **Completo** | `terraform.tfvars.example` | 2 | Multi-AZ `db.t4g.medium`, 100 GB | 2 × `cache.t4g.small` | 2 tareas | ≈ 330–390 | ≈ 4–5 |

El perfil demo usa **us-east-1**, la misma región del despliegue, y conserva RDS Proxy, WAF, CloudFront y las alarmas. Lo que se sacrifica: failover Multi-AZ, salida redundante por AZ, una tarea y tamaño de base/cache. Es suficiente para una sustentación, no para producción.

Si necesitas **sa-east-1 (São Paulo)** por cercanía o cumplimiento, cambia `aws_region` y `azs`: el costo mensual sube ~25–30 % y para 5–6 h la diferencia es menor a US$ 1.

## Decisiones de diseño (y diferencias con el diagrama)

1. **ALB interno + CloudFront VPC Origin.**
   El ALB no es público: solo CloudFront llega a él a través de un *VPC origin*. El tramo CloudFront → ALB usa **HTTP** dentro de la VPC (el ALB no puede tener un certificado ACM para su DNS interno, que es el nombre que CloudFront valida); el tramo usuario → CloudFront es HTTPS con el certificado de us-east-1. Esto evita el bypass del WAF que tenía el diseño original.

2. **Despliegue rolling, no azul-verde (todavía).**
   El servicio ECS usa `deployment_minimum_healthy_percent = 100` y circuit breaker: no hay caída, pero no es el azul-verde de CodeDeploy del diagrama. Para agregarlo hacen falta: segundo target group, `deployment_controller = CODE_DEPLOY`, aplicación y deployment group de CodeDeploy, y el pipeline (CodePipeline + CodeBuild + `appspec.yaml`/`taskdef.json`). Es la siguiente iteración natural; la infraestructura ya expone ECR, ALB y el servicio.

3. **RLS por local.**
   Terraform crea la base y el proxy; el aislamiento con `tenant_id`/`local_id` + Row Level Security es responsabilidad de las migraciones de la aplicación (no se puede expresar en Terraform sin ejecutar SQL).

4. **Lambda con `pg8000`.**
   Las funciones incluyen `requirements.txt` y se empaquetan con `archive_file`. Ejecuta `scripts/build_lambdas.sh` (o `.ps1`) **antes** de `terraform apply` para que `pg8000` quede dentro del zip. Sin ese paso, la función se despliega pero falla al conectar.

5. **Imagen de prueba.**
   Por defecto se usa `public.ecr.aws/docker/library/python:3.12-slim` con `http.server` en 8080, para que el ALB tenga un target sano desde el primer apply. Reemplázala por la imagen real cuando esté en ECR.

6. **Dominio opcional.**
   Sin `domain_name`/`hosted_zone_id`, CloudFront entrega su dominio `*.cloudfront.net` y no se crea el certificado (no hay DNS que validar).

7. **Canario opcional.**
   `enable_canary = true` crea el canario de Synthetics contra `https://<app>/api/health`. Con la imagen de prueba ese path devuelve 404, así que déjalo en `false` hasta publicar la API real.

## Costos aproximados del perfil completo (us-east-1, uso bajo)

Precios on-demand de orden de magnitud, **sin impuestos** y con la configuración por defecto (2 tareas, 2 NAT, RDS Multi-AZ, 2 nodos Redis). Confirma con AWS Pricing Calculator.

| Recurso | Configuración | USD/mes aprox. |
|---|---|---|
| RDS PostgreSQL | `db.t4g.medium` Multi-AZ, 100 GB gp3 | 120–140 |
| RDS Proxy | 2 vCPU | 20–25 |
| ECS Fargate | 2 tareas 0.5 vCPU / 1 GB, 24×7 | 35–40 |
| ElastiCache | 2 nodos `cache.t4g.small` Multi-AZ | 45–55 |
| NAT Gateway | 2 unidades, poco tráfico | 65–75 |
| ALB interno | 1, poco tráfico | 24–30 |
| CloudFront + WAF | poco tráfico, 3 reglas | 10–15 |
| CloudWatch + X-Ray | 5–15 GB de logs, 9 alarmas | 8–12 |
| AWS Backup | 35 días, ~30 GB | 2–5 |
| GuardDuty | cuenta pequeña | 3–8 |
| KMS + Secrets Manager | 1 llave, 2 secretos | 2–3 |
| S3 + ECR + SQS + Lambda + SNS | uso bajo | 2–5 |
| Route 53 + transferencia | queries y datos | 2–5 |
| **Total** | | **≈ 330–390** |

Los NAT Gateway y RDS Multi-AZ son los rubros que más pesan. El perfil demo baja a **≈ 170–190** con un NAT, RDS Single-AZ `db.t4g.small`, un nodo Redis `cache.t4g.micro` y una tarea Fargate; se pierde la alta disponibilidad del diagrama.

No hay pago inicial: el cobro es por hora/segundo desde el despliegue. Cognito (<50k MAU), ACM y CloudTrail (management events) no generan costo con este uso.

### Otras regiones

| Región | Total/mes aprox. | Diferencia vs us-east-1 |
|---|---|---|
| us-east-1 (N. Virginia) | 330–390 | — |
| us-east-2 (Ohio) | 320–380 | ≈ −2 % |
| us-west-2 (Oregon) | 330–390 | ≈ 0 % |
| eu-west-1 (Irlanda) | 380–450 | ≈ +12–15 % |
| sa-east-1 (São Paulo) | 430–540 | ≈ +30 % |

CloudFront, WAF y ACM no cambian (son globales); cambian RDS, ECS, NAT, ElastiCache y ALB. Para cambiar de región ajusta `aws_region` y `azs`, y usa **otro state/workspace**: el estado de Terraform es regional y los nombres de bucket son globales.

### Despliegue corto (demo de 5–6 h)

El costo es aproximadamente **US$ 4–5 en us-east-1** con el perfil completo; con el **perfil demo** baja a **≈ US$ 2.5–3.5**, más el tiempo de creación/destrucción (RDS y CloudFront tardan). No hay pago inicial. Recuerda ejecutar `terraform destroy` al terminar: en `dev` el ECR se borra con imágenes, el vault de Backup se fuerza y los secretos se eliminan de inmediato.

## Destruir

```bash
terraform destroy
```

Notas: en `dev` (`environment != "prod"`) el repositorio ECR se elimina aunque tenga imágenes (`force_delete`), el vault de Backup se vacía (`force_destroy`), los secretos se borran de inmediato (`recovery_window_in_days = 0`) y RDS no deja snapshot final. En `prod` esos flags cambian para proteger los datos. CloudFront tarda ~15 minutos en eliminarse; RDS y el Proxy, ~10 minutos.

## Estado y seguridad

- El estado local contiene credenciales (contraseñas de RDS/Redis). Para trabajo real, configura el backend S3 de `providers.tf` y bloquea el bucket.
- `terraform.tfvars` y `*.tfstate` están en `.gitignore`.
- Las contraseñas se generan con `random_password`; no se imprimen en outputs.
- Los security groups conservan la salida por defecto de AWS; para producción, restríngela a los puertos y destinos que realmente se usan.

## Siguientes pasos sugeridos

1. Pipeline CI/CD (CodePipeline + CodeBuild + CodeDeploy azul-verde) y su `appspec.yaml`.
2. HTTPS en el tramo CloudFront → ALB (si se adopta un ALB público con certificado, o un proxy TLS interno).
3. RLS y migraciones de base dentro del pipeline de la aplicación.
4. Alarmas de Synthetics y dashboard operativo por capa.
