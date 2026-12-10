resource "aws_backup_vault" "this" {
  name          = "${local.name}-vault"
  kms_key_arn   = aws_kms_key.this.arn
  force_destroy = var.environment != "prod"

  tags = { Name = "${local.name}-vault" }
}

resource "aws_backup_plan" "this" {
  name = "${local.name}-plan"

  rule {
    rule_name         = "diario"
    target_vault_name = aws_backup_vault.this.name
    schedule          = "cron(0 8 * * ? *)"

    lifecycle {
      delete_after = var.backup_retention_days
    }

    recovery_point_tags = {
      Environment = var.environment
      Project     = var.project
    }
  }

  tags = { Name = "${local.name}-plan" }
}

resource "aws_backup_selection" "rds" {
  name         = "${local.name}-rds"
  iam_role_arn = aws_iam_role.backup.arn
  plan_id      = aws_backup_plan.this.id

  resources = [aws_db_instance.this.arn]
}
