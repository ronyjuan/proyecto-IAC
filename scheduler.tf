# Cierre diario. La hora es por local en la aplicación; aquí se programa el
# barrido general a las 03:00 de Lima (08:00 UTC).
resource "aws_scheduler_schedule" "cierre" {
  name       = "${local.name}-cierre"
  group_name = "default"

  flexible_time_window {
    mode = "OFF"
  }

  schedule_expression          = "cron(0 3 * * ? *)"
  schedule_expression_timezone = "America/Lima"

  target {
    arn      = aws_lambda_function.close.arn
    role_arn = aws_iam_role.scheduler.arn
    input    = jsonencode({ scope = "all" })
  }
}
