resource "aws_s3_bucket_versioning" "artifacts" {
  bucket = aws_s3_bucket.artifacts.id

  versioning_configuration {
    status = "Enabled"
  }
}

data "archive_file" "canary" {
  count = var.enable_canary ? 1 : 0

  type        = "zip"
  source_dir  = "${path.module}/canary"
  output_path = "${path.module}/.build/canary.zip"
}

resource "aws_s3_object" "canary" {
  count = var.enable_canary ? 1 : 0

  bucket      = aws_s3_bucket.artifacts.id
  key         = "canary/canary.zip"
  source      = data.archive_file.canary[0].output_path
  source_hash = data.archive_file.canary[0].output_base64sha256
}

resource "aws_synthetics_canary" "this" {
  count = var.enable_canary ? 1 : 0

  name                 = "${local.name}-api-health"
  artifact_s3_location = "s3://${aws_s3_bucket.artifacts.id}/canary"
  execution_role_arn   = aws_iam_role.canary.arn
  handler              = "index.handler"
  runtime_version      = "syn-nodejs-puppeteer-9.0"
  start_canary         = true

  s3_bucket  = aws_s3_bucket.artifacts.id
  s3_key     = aws_s3_object.canary[0].key
  s3_version = aws_s3_object.canary[0].version_id

  schedule {
    expression = var.canary_schedule
  }

  run_config {
    timeout_in_seconds = 60
    memory_in_mb       = 960
    active_tracing     = false

    environment_variables = {
      TARGET_URL = "${local.app_url}/api/health"
    }
  }

  success_retention_period = 2
  failure_retention_period = 31
}
