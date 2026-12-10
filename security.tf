resource "aws_security_group" "alb" {
  name        = "${local.name}-alb"
  description = "ALB interno (recibe del VPC origin de CloudFront)"
  vpc_id      = aws_vpc.this.id
}

resource "aws_security_group" "ecs" {
  name        = "${local.name}-ecs"
  description = "Tareas ECS Fargate de la API"
  vpc_id      = aws_vpc.this.id
}

resource "aws_security_group" "proxy" {
  name        = "${local.name}-rds-proxy"
  description = "RDS Proxy"
  vpc_id      = aws_vpc.this.id
}

resource "aws_security_group" "rds" {
  name        = "${local.name}-rds"
  description = "RDS PostgreSQL (solo desde RDS Proxy)"
  vpc_id      = aws_vpc.this.id
}

resource "aws_security_group" "redis" {
  name        = "${local.name}-redis"
  description = "ElastiCache Redis"
  vpc_id      = aws_vpc.this.id
}

resource "aws_security_group" "lambda" {
  name        = "${local.name}-lambda"
  description = "Funciones Lambda en la VPC"
  vpc_id      = aws_vpc.this.id
}

resource "aws_security_group" "endpoints" {
  name        = "${local.name}-vpce"
  description = "VPC endpoints de interfaz"
  vpc_id      = aws_vpc.this.id
}

# --- CloudFront VPC origin -> ALB -------------------------------------------
# El VPC origin crea ENIs dentro de la VPC; el ALB acepta HTTP desde el CIDR
# privado. El tráfico nunca sale a Internet.
resource "aws_security_group_rule" "alb_ingress_vpc" {
  type              = "ingress"
  security_group_id = aws_security_group.alb.id
  from_port         = 80
  to_port           = 80
  protocol          = "tcp"
  cidr_blocks       = [var.vpc_cidr]
}

# --- ALB -> ECS --------------------------------------------------------------
resource "aws_security_group_rule" "alb_egress_ecs" {
  type                     = "egress"
  security_group_id        = aws_security_group.alb.id
  from_port                = var.container_port
  to_port                  = var.container_port
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.ecs.id
}

resource "aws_security_group_rule" "ecs_ingress_alb" {
  type                     = "ingress"
  security_group_id        = aws_security_group.ecs.id
  from_port                = var.container_port
  to_port                  = var.container_port
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.alb.id
}

# Salida general de ECS (NAT + endpoints + RDS Proxy + Redis).
resource "aws_security_group_rule" "ecs_egress_all" {
  type              = "egress"
  security_group_id = aws_security_group.ecs.id
  from_port         = 0
  to_port           = 0
  protocol          = "-1"
  cidr_blocks       = ["0.0.0.0/0"]
}

# --- ECS / Lambda -> RDS Proxy ----------------------------------------------
resource "aws_security_group_rule" "proxy_ingress_ecs" {
  type                     = "ingress"
  security_group_id        = aws_security_group.proxy.id
  from_port                = 5432
  to_port                  = 5432
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.ecs.id
}

resource "aws_security_group_rule" "proxy_ingress_lambda" {
  type                     = "ingress"
  security_group_id        = aws_security_group.proxy.id
  from_port                = 5432
  to_port                  = 5432
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.lambda.id
}

resource "aws_security_group_rule" "proxy_egress_rds" {
  type                     = "egress"
  security_group_id        = aws_security_group.proxy.id
  from_port                = 5432
  to_port                  = 5432
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.rds.id
}

resource "aws_security_group_rule" "rds_ingress_proxy" {
  type                     = "ingress"
  security_group_id        = aws_security_group.rds.id
  from_port                = 5432
  to_port                  = 5432
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.proxy.id
}

# --- ECS -> Redis ------------------------------------------------------------
resource "aws_security_group_rule" "redis_ingress_ecs" {
  type                     = "ingress"
  security_group_id        = aws_security_group.redis.id
  from_port                = 6379
  to_port                  = 6379
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.ecs.id
}

# --- Lambda --------------------------------------------------------------
resource "aws_security_group_rule" "lambda_egress_all" {
  type              = "egress"
  security_group_id = aws_security_group.lambda.id
  from_port         = 0
  to_port           = 0
  protocol          = "-1"
  cidr_blocks       = ["0.0.0.0/0"]
}

# --- VPC endpoints -----------------------------------------------------------
resource "aws_security_group_rule" "endpoints_ingress_vpc" {
  type              = "ingress"
  security_group_id = aws_security_group.endpoints.id
  from_port         = 443
  to_port           = 443
  protocol          = "tcp"
  cidr_blocks       = [var.vpc_cidr]
}

resource "aws_security_group_rule" "endpoints_egress_all" {
  type              = "egress"
  security_group_id = aws_security_group.endpoints.id
  from_port         = 0
  to_port           = 0
  protocol          = "-1"
  cidr_blocks       = ["0.0.0.0/0"]
}
