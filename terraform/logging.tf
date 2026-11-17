# New resources. The original file defined no logging at all, which limited
# visibility and auditability (STRIDE: Repudiation).

# One multi-region trail for management events. The first copy of management
# events in an account is free; only S3 storage is billed. If the account
# already has a trail, this second copy is charged (see docs/costs.md).
resource "aws_cloudtrail" "main" {
  #checkov:skip=CKV_AWS_252:SNS notifications for log delivery are not needed in the lab.
  #checkov:skip=CKV2_AWS_10:CloudWatch Logs integration adds ingestion cost; logs are kept in S3.
  name                          = local.trail_name
  s3_bucket_name                = aws_s3_bucket.logs.id
  s3_key_prefix                 = "cloudtrail"
  include_global_service_events = true
  is_multi_region_trail         = true
  enable_log_file_validation    = true
  kms_key_id                    = aws_kms_key.main.arn

  depends_on = [aws_s3_bucket_policy.logs]
}

# VPC flow logs delivered to S3 (cheaper than CloudWatch Logs).
resource "aws_flow_log" "vpc" {
  vpc_id                   = aws_vpc.main.id
  traffic_type             = "ALL"
  log_destination_type     = "s3"
  log_destination          = "${aws_s3_bucket.logs.arn}/vpc-flow-logs/"
  max_aggregation_interval = 600

  tags = {
    Name = "${local.name_prefix}-vpc-flow-logs"
  }

  depends_on = [aws_s3_bucket_policy.logs]
}
