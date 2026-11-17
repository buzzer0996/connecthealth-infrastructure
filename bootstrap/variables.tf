variable "aws_region" {
  description = "Region of the state bucket. Use the same region as the main configuration."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project name used in the state bucket name."
  type        = string
  default     = "connecthealth"

  validation {
    condition     = can(regex("^[a-z0-9-]{3,20}$", var.project_name))
    error_message = "project_name must be 3-20 characters: lowercase letters, digits and hyphens."
  }
}

variable "force_destroy" {
  description = "Allow `terraform destroy` to delete the state bucket with all state versions. Set true only for final cleanup, after the main configuration has been destroyed."
  type        = bool
  default     = false
}
