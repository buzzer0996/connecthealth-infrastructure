
# Security improvements compared with the original file

Line numbers refer to [`original/connecthealth_iac_sample.tf`](../original/connecthealth_iac_sample.tf),
which is kept unchanged as a reference (the file starts with a blank line).

## Original resources and what they became

| Original (lines) | Original configuration | Weakness | Improved implementation | File |
|---|---|---|---|---|
| `provider "aws"` (4-6) | `region = "us-east-1"`, no `terraform {}` block | Provider version not pinned; local plain-text state; no ownership tags; hard-coded region | Terraform `>= 1.11`, AWS provider `~> 6.0`; encrypted remote S3 state with S3-native locking; `default_tags` (Project, Environment, Owner, ManagedBy); `var.aws_region` | `versions.tf`, `providers.tf`, `bootstrap/` |
| `aws_s3_bucket.public_data` (8-11) | `acl = "public-read"` (line 10) | Bucket listing open to anonymous users (AllUsers); no versioning, access logging, public access block or customer-managed encryption; deprecated inline `acl` argument | Renamed `app_data` (it is now private). ACL removed and ACLs disabled (`BucketOwnerEnforced`); all four Block Public Access settings; versioning; SSE-KMS with the project key and Bucket Keys; server access logging; TLS-only bucket policy; lifecycle for old versions; name built from variables and account ID | `s3.tf` |
| `aws_instance.web_server` (13-20) | Placeholder AMI (line 14), `t2.micro` (line 15), tag `InsecureWebServer` | Unverifiable image; no IMDSv2 enforcement; no root-volume encryption; default VPC and default security group; no instance profile | Latest Amazon-owned Amazon Linux 2023 AMI (`data.aws_ami`); `var.instance_type` (default `t3.micro`); IMDSv2 required (hop limit 1); encrypted gp3 root volume; dedicated subnet; `web` security group attached; SSM-only instance role; nginx installed by `user_data` | `compute.tf`, `user_data.sh` |
| `aws_security_group.open_web` (22-38) | Ingress TCP 0-65535 from `0.0.0.0/0` (25-30); egress all to `0.0.0.0/0` (32-37); description `"..."` (24) | All TCP ports open to the internet; unrestricted egress; undocumented; never attached to the instance | Replaced by a dedicated `web` security group with no ingress rules and outbound TCP 443 only. The group is explicitly attached to the EC2 instance in the dedicated VPC. Web access is provided through SSM port forwarding, not direct inbound connectivity. | `security_groups.tf`, `compute.tf` |
| `aws_iam_user.developer` (40-43) | Permanent IAM user `dev_user` | Long-lived identity; no MFA enforcement; credentials would be managed outside the code | Removed. Replaced by an IAM Identity Center permission set with a 1-hour session (default) or, as a fallback, an IAM role with a 1-hour maximum session that requires MFA. No IAM user and no access keys are created | `iam.tf` |
| `aws_iam_user_policy.insecure_policy` (45-57) | `Action = "*"`, `Effect = "Allow"`, `Resource = "*"` (52-54) | Unrestricted administrator rights over the whole account | Least-privilege policy: read/write only on the app data bucket, KMS use only through S3, Session Manager only on this instance, own sessions only, and read-only `Describe` calls | `iam.tf` |

## Added resources

Each was added only because one of the original resources needed it to be
secure or to work. See [architecture.md](architecture.md#why-each-additional-resource-exists).

| Added | Needed for |
|---|---|
| VPC, public subnet, internet gateway, route table | Explicit network for the web server; outbound internet route for SSM connectivity and package installation |
| Default security group lockdown | Prevents the silent fallback that affected the original instance |
| Web server IAM role and instance profile | Session Manager instead of SSH |
| Identity Center permission set (or MFA role) | Replaces `dev_user` and its admin policy |
| KMS key and alias | Encryption of app data and CloudTrail logs |
| Logs bucket, CloudTrail, VPC flow logs | Auditability (original had no logging) |
| `bootstrap/` state bucket | Secure remote state |

## Accepted risks (documented exceptions)

Scanner findings that are accepted for cost reasons in the lab are skipped
inline, next to the resource, with the reason. None of them reintroduce an
issue from the original file.

| Finding | Resource | Reason | Production fix |
|---|---|---|---|
| Public IPv4 on instance (CKV_AWS_88 / AVD-AWS-0009) | `aws_instance.web_server` | Needed for outbound connectivity to public SSM endpoints without a NAT gateway or VPC endpoints; no inbound security group rules are configured | Private subnet + SSM interface endpoints or NAT |
| Egress 443 to `0.0.0.0/0` (CKV_AWS_382 / AVD-AWS-0104) | `aws_security_group.web` | Public SSM endpoints and package repositories have no fixed IPs | VPC endpoints, egress proxy or AWS Network Firewall |
| Plain HTTP on port 80 | Nginx on the EC2 instance | The low-cost demo does not configure application-level TLS; access is through SSM port forwarding and the instance has no inbound security group rules | ALB with ACM certificate, HTTPS only |
| Detailed monitoring off (CKV_AWS_126) | `aws_instance.web_server` | Paid feature | Enable with CloudWatch alarms |
| No CloudWatch Logs / SNS for CloudTrail (CKV2_AWS_10, CKV_AWS_252) | `aws_cloudtrail.main` | Ingestion cost | Send to CloudWatch Logs with metric filters and alarms |
| SSE-S3 on logs bucket (CKV_AWS_145 / AVD-AWS-0132) | `aws_s3_bucket.logs` | Required by S3 server access log delivery | Separate buckets per log type |
| No replication / event notifications (CKV_AWS_144, CKV2_AWS_62) | Buckets | Cost, no consumer | Cross-region replication for critical data |
| `Describe*` with `Resource "*"` (CKV_AWS_356 / AVD-AWS-0057) | Developer policy | These actions do not support resource-level permissions | None needed |
