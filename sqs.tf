resource "aws_sqs_queue" "pedidos_dlq" {
  name                              = "${local.name}-pedidos-dlq"
  message_retention_seconds         = 1209600
  kms_master_key_id                 = aws_kms_key.this.arn
  kms_data_key_reuse_period_seconds = 300

  tags = { Name = "${local.name}-pedidos-dlq" }
}

resource "aws_sqs_queue" "pedidos" {
  name                              = "${local.name}-pedidos"
  visibility_timeout_seconds        = 300
  message_retention_seconds         = 345600
  kms_master_key_id                 = aws_kms_key.this.arn
  kms_data_key_reuse_period_seconds = 300

  redrive_policy = jsonencode({
    deadLetterTargetArn = aws_sqs_queue.pedidos_dlq.arn
    maxReceiveCount     = 5
  })

  tags = { Name = "${local.name}-pedidos" }
}
