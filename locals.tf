data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}

locals {
  name = lower(replace("${var.project}-${var.environment}", "_", "-"))

  tags = merge(
    {
      Project     = var.project
      Environment = var.environment
      ManagedBy   = "terraform"
    },
    var.tags,
  )

  account_id = data.aws_caller_identity.current.account_id
  partition  = data.aws_partition.current.partition

  enable_dns = var.domain_name != "" && var.hosted_zone_id != ""
  nat_count  = var.single_nat_gateway ? 1 : length(var.azs)

  frontend_bucket_name = "${local.name}-frontend-${local.account_id}"
  logs_bucket_name     = "${local.name}-logs-${local.account_id}"

  app_url = local.enable_dns ? "https://${var.domain_name}" : "https://${aws_cloudfront_distribution.this.domain_name}"
}
