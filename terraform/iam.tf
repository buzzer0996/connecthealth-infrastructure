
# ===========================================================================
# Developer access
# Original:
#   aws_iam_user.developer (lines 40-43)              - permanent IAM user "dev_user"
#   aws_iam_user_policy.insecure_policy (lines 45-57)  - Action "*", Effect "Allow",
#                                                        Resource "*" (lines 52-54)
#
# Replaced by short-lived, least-privilege access. No permanent IAM user and no
# long-term access keys are created:
#   - "identity_center" (default): an IAM Identity Center permission set with a
#     one-hour session. Developers sign in with `aws sso login`.
#   - "iam_role" (fallback): an IAM role with a one-hour maximum session that
#     existing principals can assume only with MFA.
# Both use the same least-privilege policy below, scoped to this project's
# resources by ARN.
# ===========================================================================

# trivy:ignore:AVD-AWS-0057 Only non-resource-scopable Describe/Get actions use "*"; all write actions are scoped by ARN.
data "aws_iam_policy_document" "developer" {
  #checkov:skip=CKV_AWS_356:The Describe* actions in DescribeForTroubleshooting do not support resource-level permissions; all write actions are scoped to specific ARNs.
  statement {
    sid       = "ListAppDataBucket"
    actions   = ["s3:ListBucket", "s3:GetBucketLocation"]
    resources = [aws_s3_bucket.app_data.arn]
  }

  statement {
    sid = "ReadWriteAppDataObjects"
    actions = [
      "s3:GetObject",
      "s3:GetObjectVersion",
      "s3:PutObject",
      "s3:DeleteObject",
    ]
    resources = ["${aws_s3_bucket.app_data.arn}/*"]
  }

  # Objects are encrypted with the project KMS key, so S3 needs these
  # permissions on the caller's behalf. kms:ViaService limits use to S3.
  statement {
    sid       = "UseProjectKeyThroughS3Only"
    actions   = ["kms:Decrypt", "kms:GenerateDataKey"]
    resources = [aws_kms_key.main.arn]

    condition {
      test     = "StringEquals"
      variable = "kms:ViaService"
      values   = ["s3.${var.aws_region}.amazonaws.com"]
    }
  }

  statement {
    sid = "DescribeForTroubleshooting"
    actions = [
      "ec2:DescribeInstances",
      "ec2:DescribeInstanceStatus",
      "ssm:DescribeInstanceInformation",
      "ssm:DescribeSessions",
      "ssm:GetConnectionStatus",
    ]
    resources = ["*"]
  }

  # Shell access and port forwarding to this web server through Session Manager.
  statement {
    sid     = "StartSessionOnWebServer"
    actions = ["ssm:StartSession"]
    resources = [
      aws_instance.web_server.arn,
      "arn:${local.partition}:ssm:${var.aws_region}:${local.account_id}:document/SSM-SessionManagerRunShell",
      "arn:${local.partition}:ssm:${var.aws_region}::document/AWS-StartPortForwardingSession",
    ]
  }

  # Developers can only resume or end their own sessions.
  statement {
    sid       = "ManageOwnSessions"
    actions   = ["ssm:ResumeSession", "ssm:TerminateSession"]
    resources = ["arn:${local.partition}:ssm:*:${local.account_id}:session/*"]

    condition {
      test     = "StringLike"
      variable = "ssm:resourceTag/aws:ssmmessages:session-id"
      values   = ["$${aws:userid}*"]
    }
  }
}

# --- Option 1 (default): IAM Identity Center permission set -------------------
# Requires an Identity Center organization instance. Permission sets must be
# managed from the AWS Organizations management account or a delegated
# administrator account (see docs/deployment.md).

data "aws_ssoadmin_instances" "this" {
  provider = aws.identity_center
  count    = var.developer_access_mode == "identity_center" ? 1 : 0
}

data "aws_identitystore_user" "developer" {
  provider = aws.identity_center
  count    = var.developer_access_mode == "identity_center" && var.identity_center_user_email != null ? 1 : 0

  identity_store_id = data.aws_ssoadmin_instances.this[0].identity_store_ids[0]

  alternate_identifier {
    unique_attribute {
      attribute_path  = "UserName"
      attribute_value = var.identity_center_user_email
    }
  }
}

locals {
  sso_instance_arn = try(tolist(data.aws_ssoadmin_instances.this[0].arns)[0], null)
}

resource "aws_ssoadmin_permission_set" "developer" {
  provider = aws.identity_center
  count    = var.developer_access_mode == "identity_center" ? 1 : 0

  name             = var.identity_center_permission_set_name
  description      = "ConnectHealth developer: app data bucket and Session Manager on the web server"
  instance_arn     = local.sso_instance_arn
  session_duration = "PT1H"

  lifecycle {
    precondition {
      condition     = local.sso_instance_arn != null
      error_message = "No IAM Identity Center instance found. Enable Identity Center (organization instance) or set developer_access_mode = \"iam_role\"."
    }
  }
}

resource "aws_ssoadmin_permission_set_inline_policy" "developer" {
  provider = aws.identity_center
  count    = var.developer_access_mode == "identity_center" ? 1 : 0

  instance_arn       = local.sso_instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.developer[0].arn
  inline_policy      = data.aws_iam_policy_document.developer.json
}

resource "aws_ssoadmin_account_assignment" "developer" {
  provider = aws.identity_center
  count    = var.developer_access_mode == "identity_center" && var.identity_center_user_email != null ? 1 : 0

  instance_arn       = local.sso_instance_arn
  permission_set_arn = aws_ssoadmin_permission_set.developer[0].arn
  principal_type     = "USER"
  principal_id       = data.aws_identitystore_user.developer[0].user_id
  target_type        = "AWS_ACCOUNT"
  target_id          = local.account_id
}

# --- Option 2 (fallback): IAM role with MFA and short sessions -----------------

data "aws_iam_policy_document" "developer_trust" {
  statement {
    sid     = "AssumeWithMFA"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "AWS"
      identifiers = length(var.developer_trusted_principal_arns) > 0 ? var.developer_trusted_principal_arns : ["arn:${local.partition}:iam::${local.account_id}:root"]
    }

    condition {
      test     = "Bool"
      variable = "aws:MultiFactorAuthPresent"
      values   = ["true"]
    }
  }
}

resource "aws_iam_role" "developer" {
  count = var.developer_access_mode == "iam_role" ? 1 : 0

  name                 = "${local.name_prefix}-developer"
  description          = "ConnectHealth developer: short-lived, least-privilege access (MFA required)"
  assume_role_policy   = data.aws_iam_policy_document.developer_trust.json
  max_session_duration = 3600
}

resource "aws_iam_role_policy" "developer" {
  count = var.developer_access_mode == "iam_role" ? 1 : 0

  name   = "${local.name_prefix}-developer-least-privilege"
  role   = aws_iam_role.developer[0].id
  policy = data.aws_iam_policy_document.developer.json
}
