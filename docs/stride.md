
# STRIDE threat analysis

Based on the EAIDCC Week 5 threat model of the original
`connecthealth_iac_sample.tf`. "Before" describes the original file (line
numbers from `original/`), "After" the controls in this repository and any
residual risk.

| STRIDE category | Before (original file) | After (this repository) | Residual risk |
|---|---|---|---|
| **Spoofing identity** | `aws_iam_user.developer` (40-43): permanent IAM user with no MFA enforcement. No credentials are created in the file, but any keys issued later would be long-lived. | No IAM user. Developers use IAM Identity Center (1-hour sessions) or an MFA-protected role (1-hour maximum). No SSH keys: Session Manager uses IAM identity. | Compromise of an Identity Center user; mitigated by MFA in Identity Center. |
| **Tampering with data** | Bucket (8-11) without versioning; wildcard policy (52-54) allows any principal using `dev_user` to overwrite or delete data; `open_web` (25-30) would expose every TCP port once attached. | Versioning on all buckets; write access limited to the developer policy and the app bucket ARN; no inbound security group rules; CloudTrail log file validation detects log tampering. | The demo uses HTTP between the local browser and the forwarded instance port; the SSM session to AWS Systems Manager is encrypted with TLS. |
| **Repudiation** | No logging resources in the file, which limits visibility and auditability. Generic `dev_user` name. | Multi-region CloudTrail with log file validation and KMS encryption; VPC flow logs; S3 server access logs; individual Identity Center identities; ownership tags. | Logs stored in the same account; production would use a separate log-archive account. |
| **Information disclosure** | `acl = "public-read"` (10): anonymous users may list the bucket and enumerate object keys (reading objects would need further permissions not in the file). Unrestricted egress (32-37). | Private bucket: Block Public Access, ACLs disabled, SSE-KMS, TLS-only policy. Egress limited to TCP 443. IMDSv2 required. No inbound security group rules; web access is through SSM port forwarding. | The demo application uses HTTP on the forwarded local connection; the lab page must not contain real data. |
| **Denial of service** | `open_web` would expose all TCP ports to scanning and flooding; single burstable `t2.micro`; public listing could create request costs. | No inbound security group rules and no public bucket. | Still a single small instance, without application-level rate limiting or high availability (accepted for the lab; production: ALB + Auto Scaling across AZs, AWS WAF). |
| **Elevation of privilege** | `aws_iam_user_policy.insecure_policy` (45-57): `Action "*"`, `Effect "Allow"`, `Resource "*"` (52-54) gives full administrator rights. | Least-privilege policy scoped by ARN; no `iam:*`, no `kms:*` for developers; KMS use only through S3; instance role limited to `AmazonSSMManagedInstanceCore`. | Administrators who deploy the stack still need broad rights; use a separate, audited deployment role. |
