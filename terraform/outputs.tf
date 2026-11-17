output "vpc_id" {
  description = "ID of the dedicated VPC."
  value       = aws_vpc.main.id
}

output "public_subnet_id" {
  description = "ID of the public subnet hosting the web server."
  value       = aws_subnet.public.id
}

output "web_server_instance_id" {
  description = "Instance ID of the web server (use it with Session Manager)."
  value       = aws_instance.web_server.id
}

output "ssm_port_forward_command" {
  description = "Command to access the web application through SSM port forwarding."
  value       = "aws ssm start-session --region ${var.aws_region} --target ${aws_instance.web_server.id} --document-name AWS-StartPortForwardingSession --parameters \"portNumber=80,localPortNumber=8080\""
}

output "app_data_bucket_name" {
  description = "Name of the private, encrypted app data bucket."
  value       = aws_s3_bucket.app_data.bucket
}

output "logs_bucket_name" {
  description = "Name of the logs bucket (CloudTrail, VPC flow logs, S3 access logs)."
  value       = aws_s3_bucket.logs.bucket
}

output "kms_key_arn" {
  description = "ARN of the customer-managed KMS key."
  value       = aws_kms_key.main.arn
}

output "cloudtrail_arn" {
  description = "ARN of the CloudTrail trail."
  value       = aws_cloudtrail.main.arn
}

output "developer_permission_set_arn" {
  description = "ARN of the IAM Identity Center permission set (developer_access_mode = \"identity_center\")."
  value       = try(aws_ssoadmin_permission_set.developer[0].arn, null)
}

output "developer_role_arn" {
  description = "ARN of the MFA-protected developer role (developer_access_mode = \"iam_role\")."
  value       = try(aws_iam_role.developer[0].arn, null)
}