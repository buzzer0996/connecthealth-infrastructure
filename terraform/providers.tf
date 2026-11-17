# Original: provider "aws" (lines 4-6) with a hard-coded region and no tags.
# Credentials are never configured here: Terraform uses the standard AWS
# credential chain (IAM Identity Center / `aws sso login`, environment
# variables or an assumed role).

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      Owner       = var.owner
      ManagedBy   = "terraform"
      Repository  = "secure-connecthealth-infrastructure"
    }
  }
}

provider "aws" {
  alias  = "identity_center"
  region = "us-east-1"
}