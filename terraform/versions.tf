# Original file: no terraform {} block, so provider version and state location
# were left to chance (latest provider, local plain-text state).

terraform {
  # 1.11+ is required for S3-native state locking (use_lockfile).
  required_version = ">= 1.11.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Partial backend configuration. The state bucket is created once by
  # ../bootstrap and its values are supplied at init time:
  #   terraform init -backend-config=backend.hcl
  # See backend.hcl.example. CI runs `terraform init -backend=false`.
  backend "s3" {}
}
