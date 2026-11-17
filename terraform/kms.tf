# New resource: customer-managed key for the app data bucket (SSE-KMS) and for
# CloudTrail log files. The original bucket had no encryption configuration.
# Cost: about USD 1 per month plus requests (S3 Bucket Keys keep requests low).

data "aws_iam_policy_document" "kms" {
  #checkov:skip=CKV_AWS_109:Key policy. Resource "*" in a key policy means this key only; the root statement is the AWS default that delegates access to IAM policies.
  #checkov:skip=CKV_AWS_111:Key policy. Resource "*" means this key only (AWS default key policy statement).
  #checkov:skip=CKV_AWS_356:Key policy. Resource "*" means this key only (AWS default key policy statement).
  # Standard statement: lets IAM policies in this account grant use of the key.
  # Without it the key could become unmanageable.
  statement {
    sid       = "EnableAccountIAMPolicies"
    actions   = ["kms:*"]
    resources = ["*"]

    principals {
      type        = "AWS"
      identifiers = ["arn:${local.partition}:iam::${local.account_id}:root"]
    }
  }

  statement {
    sid       = "AllowCloudTrailToEncryptLogs"
    actions   = ["kms:GenerateDataKey*"]
    resources = ["*"]

    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }

    condition {
      test     = "StringLike"
      variable = "kms:EncryptionContext:aws:cloudtrail:arn"
      values   = ["arn:${local.partition}:cloudtrail:*:${local.account_id}:trail/*"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceArn"
      values   = [local.trail_arn]
    }
  }

  statement {
    sid       = "AllowCloudTrailToDescribeKey"
    actions   = ["kms:DescribeKey"]
    resources = ["*"]

    principals {
      type        = "Service"
      identifiers = ["cloudtrail.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceArn"
      values   = [local.trail_arn]
    }
  }
}

resource "aws_kms_key" "main" {
  description             = "${local.name_prefix}: app data bucket and CloudTrail log encryption"
  enable_key_rotation     = true
  deletion_window_in_days = var.kms_deletion_window_days
  policy                  = data.aws_iam_policy_document.kms.json
}

resource "aws_kms_alias" "main" {
  name          = "alias/${local.name_prefix}"
  target_key_id = aws_kms_key.main.key_id
}
