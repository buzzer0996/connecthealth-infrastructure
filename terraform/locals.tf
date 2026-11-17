data "aws_caller_identity" "current" {}

data "aws_partition" "current" {}

locals {
  name_prefix = "${var.project_name}-${var.environment}"
  account_id  = data.aws_caller_identity.current.account_id
  partition   = data.aws_partition.current.partition

  # HTTP is the low-cost lab option. It has no encryption in transit; the
  # HTTPS production alternative (ALB + ACM) is described in docs/deployment.md.
  web_port = 80

  # Deterministic default: the "a" zone of the selected region.
  availability_zone = coalesce(var.availability_zone, "${var.aws_region}a")

  # Bucket names must be globally unique, so the account ID is appended.
  app_bucket_name  = "${local.name_prefix}-app-data-${local.account_id}"
  logs_bucket_name = "${local.name_prefix}-logs-${local.account_id}"

  # Built from known values so that the KMS key policy and the logs bucket
  # policy can reference the trail before it exists (avoids a dependency cycle).
  trail_name = "${local.name_prefix}-trail"
  trail_arn  = "arn:${local.partition}:cloudtrail:${var.aws_region}:${local.account_id}:trail/${local.trail_name}"
}
