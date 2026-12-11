output "app_url" {
  description = "URL pública de la aplicación (CloudFront o dominio propio)."
  value       = local.app_url
}

output "cloudfront_distribution_id" {
  description = "ID de la distribución de CloudFront."
  value       = aws_cloudfront_distribution.this.id
}

output "cloudfront_domain_name" {
  description = "Dominio por defecto de CloudFront."
  value       = aws_cloudfront_distribution.this.domain_name
}

output "alb_dns_name" {
  description = "DNS interno del ALB (solo accesible desde la VPC)."
  value       = aws_lb.this.dns_name
}

output "ecr_repository_url" {
  description = "Repositorio ECR para la imagen de la API."
  value       = aws_ecr_repository.app.repository_url
}

output "rds_endpoint" {
  description = "Endpoint de RDS (privado)."
  value       = aws_db_instance.this.endpoint
}

output "db_proxy_endpoint" {
  description = "Endpoint de RDS Proxy (usar desde ECS y Lambda)."
  value       = aws_db_proxy.this.endpoint
}

output "redis_primary_endpoint" {
  description = "Endpoint primario de ElastiCache."
  value       = aws_elasticache_replication_group.redis.primary_endpoint_address
}

output "sqs_queue_url" {
  description = "URL de la cola de pedidos."
  value       = aws_sqs_queue.pedidos.id
}

output "cognito_user_pool_id" {
  description = "User pool de Cognito."
  value       = aws_cognito_user_pool.this.id
}

output "cognito_client_id" {
  description = "Client ID de la SPA."
  value       = aws_cognito_user_pool_client.web.id
}

output "kms_key_arn" {
  description = "Llave KMS del proyecto."
  value       = aws_kms_key.this.arn
}

output "db_secret_arn" {
  description = "Secreto con credenciales de la base."
  value       = aws_secretsmanager_secret.db.arn
  sensitive   = true
}

output "frontend_bucket" {
  description = "Bucket del frontend estático."
  value       = aws_s3_bucket.frontend.id
}

output "logs_bucket" {
  description = "Bucket de CloudTrail."
  value       = aws_s3_bucket.logs.id
}

output "backup_vault" {
  description = "Vault de AWS Backup."
  value       = aws_backup_vault.this.name
}

output "service_name" {
  description = "Nombre del servicio ECS."
  value       = aws_ecs_service.this.name
}

output "cluster_name" {
  description = "Nombre del cluster ECS."
  value       = aws_ecs_cluster.this.name
}

output "pipeline_name" {
  description = "Nombre del pipeline de CodePipeline."
  value       = aws_codepipeline.this.name
}

output "codestar_connection_arn" {
  description = "ARN de la conexión de GitHub; se autoriza una vez en la consola."
  value       = aws_codestarconnections_connection.github.arn
}

output "codebuild_project" {
  description = "Proyecto de CodeBuild que construye la imagen."
  value       = aws_codebuild_project.app.name
}
