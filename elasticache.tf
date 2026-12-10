resource "aws_elasticache_subnet_group" "this" {
  name       = "${local.name}-redis"
  subnet_ids = aws_subnet.data[*].id

  tags = { Name = "${local.name}-redis" }
}

resource "aws_elasticache_replication_group" "redis" {
  replication_group_id = "${local.name}-redis"
  description          = "Cache de catálogo de ${local.name}"

  engine         = "redis"
  engine_version = var.redis_engine_version
  node_type      = var.redis_node_type

  num_cache_clusters          = var.redis_num_nodes
  automatic_failover_enabled  = var.redis_num_nodes > 1
  multi_az_enabled            = var.redis_num_nodes > 1
  preferred_cache_cluster_azs = slice(var.azs, 0, var.redis_num_nodes)

  subnet_group_name  = aws_elasticache_subnet_group.this.name
  security_group_ids = [aws_security_group.redis.id]

  at_rest_encryption_enabled = true
  kms_key_id                 = aws_kms_key.this.arn
  transit_encryption_enabled = true
  auth_token                 = random_password.redis.result

  snapshot_retention_limit = 7
  snapshot_window          = "05:00-06:00"
  maintenance_window       = "sun:06:00-sun:07:00"

  apply_immediately = var.environment != "prod"

  tags = { Name = "${local.name}-redis" }
}
