variable "project" {
  description = "Nombre corto del proyecto."
  type        = string
  default     = "pedidos"
}

variable "environment" {
  description = "Entorno (dev, staging, prod)."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment debe ser dev, staging o prod."
  }
}

variable "aws_region" {
  description = "Región principal de la arquitectura."
  type        = string
  default     = "us-east-1"
}

variable "azs" {
  description = "Zonas de disponibilidad (mínimo dos)."
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]

  validation {
    condition     = length(var.azs) >= 2
    error_message = "Se requieren al menos dos zonas de disponibilidad."
  }
}

variable "vpc_cidr" {
  description = "CIDR de la VPC."
  type        = string
  default     = "10.20.0.0/16"
}

variable "single_nat_gateway" {
  description = "Usa un solo NAT Gateway (más barato, sin redundancia de salida por AZ)."
  type        = bool
  default     = false
}

variable "public_subnet_cidrs" {
  description = "CIDR de las subredes públicas (una por AZ)."
  type        = list(string)
  default     = ["10.20.0.0/24", "10.20.1.0/24"]

  validation {
    condition     = length(var.public_subnet_cidrs) == length(var.azs)
    error_message = "public_subnet_cidrs debe tener una entrada por AZ."
  }
}

variable "app_subnet_cidrs" {
  description = "CIDR de las subredes privadas de aplicación (ECS, Lambda, ALB)."
  type        = list(string)
  default     = ["10.20.10.0/24", "10.20.11.0/24"]

  validation {
    condition     = length(var.app_subnet_cidrs) == length(var.azs)
    error_message = "app_subnet_cidrs debe tener una entrada por AZ."
  }
}

variable "data_subnet_cidrs" {
  description = "CIDR de las subredes privadas de datos (RDS, ElastiCache)."
  type        = list(string)
  default     = ["10.20.20.0/24", "10.20.21.0/24"]

  validation {
    condition     = length(var.data_subnet_cidrs) == length(var.azs)
    error_message = "data_subnet_cidrs debe tener una entrada por AZ."
  }
}

variable "domain_name" {
  description = "Dominio público para CloudFront (ej. pedidos.midominio.com). Vacío = dominio por defecto de CloudFront."
  type        = string
  default     = ""
}

variable "hosted_zone_id" {
  description = "ID de la hosted zone de Route 53 para domain_name."
  type        = string
  default     = ""
}

variable "container_image" {
  description = "Imagen del contenedor de la API. Por defecto, una imagen de prueba que responde en 8080."
  type        = string
  default     = "public.ecr.aws/docker/library/python:3.12-slim"
}

variable "container_command" {
  description = "Comando del contenedor. Vacío para usar el entrypoint de la imagen real."
  type        = list(string)
  default     = ["python", "-m", "http.server", "8080"]
}

variable "container_port" {
  description = "Puerto del contenedor de la API."
  type        = number
  default     = 8080
}

variable "health_check_path" {
  description = "Path de health check del ALB (/api/health para la app real)."
  type        = string
  default     = "/"
}

variable "task_cpu" {
  description = "CPU de la tarea Fargate (unidades)."
  type        = number
  default     = 512
}

variable "task_memory" {
  description = "Memoria de la tarea Fargate (MiB)."
  type        = number
  default     = 1024
}

variable "desired_count" {
  description = "Cantidad inicial de tareas."
  type        = number
  default     = 2
}

variable "min_capacity" {
  description = "Mínimo de tareas para Auto Scaling."
  type        = number
  default     = 2
}

variable "max_capacity" {
  description = "Máximo de tareas para Auto Scaling."
  type        = number
  default     = 20

  validation {
    condition     = var.max_capacity >= var.min_capacity
    error_message = "max_capacity debe ser mayor o igual a min_capacity."
  }
}

variable "enable_xray_sidecar" {
  description = "Agrega el daemon de X-Ray como sidecar en la tarea."
  type        = bool
  default     = true
}

variable "db_instance_class" {
  description = "Clase de instancia RDS."
  type        = string
  default     = "db.t4g.medium"
}

variable "db_multi_az" {
  description = "RDS Multi-AZ (alta disponibilidad). false para el perfil de demo."
  type        = bool
  default     = true
}

variable "db_engine_version" {
  description = "Versión mayor de PostgreSQL."
  type        = string
  default     = "16"
}

variable "db_name" {
  description = "Nombre de la base de datos."
  type        = string
  default     = "pedidos"
}

variable "db_username" {
  description = "Usuario administrador de la base."
  type        = string
  default     = "pedidos_admin"
}

variable "db_allocated_storage" {
  description = "Almacenamiento inicial de RDS (GB)."
  type        = number
  default     = 100
}

variable "redis_node_type" {
  description = "Tipo de nodo de ElastiCache."
  type        = string
  default     = "cache.t4g.small"
}

variable "redis_engine_version" {
  description = "Versión de Redis."
  type        = string
  default     = "7.1"
}

variable "redis_num_nodes" {
  description = "Nodos de ElastiCache (1 para el perfil de demo, 2 para Multi-AZ)."
  type        = number
  default     = 2

  validation {
    condition     = var.redis_num_nodes >= 1 && var.redis_num_nodes <= length(var.azs)
    error_message = "redis_num_nodes debe estar entre 1 y la cantidad de AZs."
  }
}

variable "log_retention_days" {
  description = "Retención de logs en CloudWatch."
  type        = number
  default     = 30
}

variable "backup_retention_days" {
  description = "Retención de AWS Backup."
  type        = number
  default     = 35
}

variable "alert_email" {
  description = "Correo para suscripción a SNS. Vacío = sin suscripción."
  type        = string
  default     = ""
}

variable "enable_guardduty" {
  description = "Activa GuardDuty en la cuenta/región."
  type        = bool
  default     = true
}

variable "enable_canary" {
  description = "Crea el canario de CloudWatch Synthetics contra /api/health."
  type        = bool
  default     = false
}

variable "canary_schedule" {
  description = "Expresión de schedule del canario."
  type        = string
  default     = "rate(1 minute)"
}

variable "github_repository" {
  description = "Repositorio de GitHub que alimenta CodePipeline."
  type        = string
  default     = "ronyjuan/proyecto-IAC"
}

variable "github_branch" {
  description = "Rama que observa CodePipeline."
  type        = string
  default     = "main"
}

variable "tags" {
  description = "Tags adicionales."
  type        = map(string)
  default     = {}
}
