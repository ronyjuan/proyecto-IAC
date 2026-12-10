data "archive_file" "inventory" {
  type        = "zip"
  source_dir  = "${path.module}/lambda/inventory"
  output_path = "${path.module}/.build/inventory.zip"
}

data "archive_file" "close" {
  type        = "zip"
  source_dir  = "${path.module}/lambda/close"
  output_path = "${path.module}/.build/close.zip"
}

locals {
  lambda_environment = {
    DB_HOST          = aws_db_proxy.this.endpoint
    DB_PORT          = "5432"
    DB_NAME          = var.db_name
    DB_SECRET_ARN    = aws_secretsmanager_secret.db.arn
    REDIS_HOST       = aws_elasticache_replication_group.redis.primary_endpoint_address
    REDIS_SECRET_ARN = aws_secretsmanager_secret.redis.arn
  }
}

resource "aws_cloudwatch_log_group" "inventory" {
  name              = "/aws/lambda/${local.name}-inventario"
  retention_in_days = var.log_retention_days
}

resource "aws_cloudwatch_log_group" "close" {
  name              = "/aws/lambda/${local.name}-cierre"
  retention_in_days = var.log_retention_days
}

resource "aws_lambda_function" "inventory" {
  function_name    = "${local.name}-inventario"
  role             = aws_iam_role.lambda.arn
  runtime          = "python3.12"
  handler          = "index.handler"
  filename         = data.archive_file.inventory.output_path
  source_code_hash = data.archive_file.inventory.output_base64sha256
  timeout          = 60
  memory_size      = 512

  environment {
    variables = local.lambda_environment
  }

  vpc_config {
    subnet_ids         = aws_subnet.app[*].id
    security_group_ids = [aws_security_group.lambda.id]
  }

  depends_on = [aws_cloudwatch_log_group.inventory]
}

resource "aws_lambda_event_source_mapping" "inventory" {
  event_source_arn = aws_sqs_queue.pedidos.arn
  function_name    = aws_lambda_function.inventory.arn
  batch_size       = 10
  enabled          = true
}

resource "aws_lambda_function" "close" {
  function_name    = "${local.name}-cierre"
  role             = aws_iam_role.lambda.arn
  runtime          = "python3.12"
  handler          = "index.handler"
  filename         = data.archive_file.close.output_path
  source_code_hash = data.archive_file.close.output_base64sha256
  timeout          = 120
  memory_size      = 512

  environment {
    variables = local.lambda_environment
  }

  vpc_config {
    subnet_ids         = aws_subnet.app[*].id
    security_group_ids = [aws_security_group.lambda.id]
  }

  depends_on = [aws_cloudwatch_log_group.close]
}
