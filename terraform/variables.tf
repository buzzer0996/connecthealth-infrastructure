# ---------------------------------------------------------------------------
# General
# ---------------------------------------------------------------------------

variable "aws_region" {
  description = "AWS region for all resources. The original file hard-coded us-east-1."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Short project name used in resource names and tags."
  type        = string
  default     = "connecthealth"

  validation {
    condition     = can(regex("^[a-z0-9-]{3,20}$", var.project_name))
    error_message = "project_name must be 3-20 characters: lowercase letters, digits and hyphens."
  }
}

variable "environment" {
  description = "Environment name used in resource names and tags."
  type        = string
  default     = "lab"

  validation {
    condition     = can(regex("^[a-z0-9-]{2,10}$", var.environment))
    error_message = "environment must be 2-10 characters: lowercase letters, digits and hyphens."
  }
}

variable "owner" {
  description = "Owner tag value (team or person responsible for the resources)."
  type        = string
  default     = "connecthealth-platform-team"
}

# ---------------------------------------------------------------------------
# Network
# ---------------------------------------------------------------------------

variable "vpc_cidr" {
  description = "CIDR block of the dedicated VPC."
  type        = string
  default     = "10.20.0.0/16"

  validation {
    condition     = can(cidrhost(var.vpc_cidr, 0))
    error_message = "vpc_cidr must be a valid IPv4 CIDR block."
  }
}

variable "public_subnet_cidr" {
  description = "CIDR block of the public subnet that hosts the web server. Must be inside vpc_cidr."
  type        = string
  default     = "10.20.1.0/24"

  validation {
    condition     = can(cidrhost(var.public_subnet_cidr, 0))
    error_message = "public_subnet_cidr must be a valid IPv4 CIDR block."
  }
}

variable "availability_zone" {
  description = "Availability Zone for the subnet. Null uses the \"a\" zone of aws_region (for example us-east-1a)."
  type        = string
  default     = null
}

# ---------------------------------------------------------------------------
# Compute
# ---------------------------------------------------------------------------

variable "instance_type" {
  description = "EC2 instance type. The original used t2.micro (previous generation); t3.micro is the current low-cost equivalent."
  type        = string
  default     = "t3.micro"
}

variable "root_volume_size_gb" {
  description = "Size of the encrypted gp3 root volume in GiB (Amazon Linux 2023 needs at least 8)."
  type        = number
  default     = 8

  validation {
    condition     = var.root_volume_size_gb >= 8 && var.root_volume_size_gb <= 30
    error_message = "root_volume_size_gb must be between 8 and 30."
  }
}

# ---------------------------------------------------------------------------
# Storage, encryption and logging
# ---------------------------------------------------------------------------

variable "noncurrent_version_retention_days" {
  description = "Days to keep previous (noncurrent) object versions in the app data bucket."
  type        = number
  default     = 30
}

variable "log_retention_days" {
  description = "Days to keep CloudTrail, VPC flow log and S3 access log objects in the logs bucket."
  type        = number
  default     = 90

  validation {
    condition     = var.log_retention_days >= 1
    error_message = "log_retention_days must be at least 1."
  }
}

variable "kms_deletion_window_days" {
  description = "Waiting period (7-30 days) before the KMS key is deleted after `terraform destroy`."
  type        = number
  default     = 7

  validation {
    condition     = var.kms_deletion_window_days >= 7 && var.kms_deletion_window_days <= 30
    error_message = "kms_deletion_window_days must be between 7 and 30."
  }
}

variable "force_destroy_buckets" {
  description = "Allow `terraform destroy` to delete the S3 buckets even if they contain objects and versions. Keep false; set true only when deliberately cleaning up (see docs/cleanup.md)."
  type        = bool
  default     = false
}

# ---------------------------------------------------------------------------
# Developer access (replaces the original dev_user and its admin policy)
# ---------------------------------------------------------------------------

variable "developer_access_mode" {
  description = "How developers get short-lived, least-privilege access: \"identity_center\" (recommended, IAM Identity Center permission set) or \"iam_role\" (fallback for accounts without an Identity Center organization instance)."
  type        = string
  default     = "identity_center"

  validation {
    condition     = contains(["identity_center", "iam_role"], var.developer_access_mode)
    error_message = "developer_access_mode must be \"identity_center\" or \"iam_role\"."
  }
}

variable "identity_center_permission_set_name" {
  description = "Name of the IAM Identity Center permission set for ConnectHealth developers."
  type        = string
  default     = "ConnectHealthDeveloper"
}

variable "identity_center_user_email" {
  description = "Email address of the Identity Center user receiving the developer permission set."
  type        = string
  default     = null
}

variable "developer_trusted_principal_arns" {
  description = "Only for developer_access_mode = \"iam_role\": existing IAM principal ARNs allowed to assume the developer role (MFA required)."
  type        = list(string)
  default     = []

  validation {
    condition     = var.developer_access_mode != "iam_role" || length(var.developer_trusted_principal_arns) > 0
    error_message = "developer_trusted_principal_arns must contain at least one ARN when developer_access_mode is \"iam_role\"."
  }

  validation {
    condition     = alltrue([for a in var.developer_trusted_principal_arns : can(regex("^arn:aws[a-z-]*:iam::[0-9]{12}:(root|user/.+|role/.+)$", a))])
    error_message = "Each entry must be an IAM account root, user or role ARN."
  }
}
