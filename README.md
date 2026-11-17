# Secure ConnectHealth Infrastructure

Security hardening of the intentionally insecure Terraform sample `connecthealth_iac_sample.tf` from the EAIDCC (Enterprise Architecture, Infrastructure Design & Cloud Computing) Week 5 threat-modelling assignment.

The project preserves the purpose of the five original configuration elements (AWS provider, S3 bucket, EC2 web server, security group and developer access) while addressing the weaknesses identified during the STRIDE analysis. Additional resources are introduced only where needed to make the infrastructure secure and functional.

This repository contains the improved Terraform configuration, supporting documentation and automated CI security checks. It does not imply that the infrastructure has already been deployed to AWS.

## Objectives

- Remove the original misconfigurations: public-read bucket ACL, all TCP ports open to the internet, unrestricted egress, unverified AMI and a permanent IAM user with `Action "*"` / `Resource "*"`.
- Replace long-lived credentials with short-lived, least-privilege access (IAM Identity Center and Session Manager instead of SSH).
- Add encryption, logging and secure Terraform state management.
- Detect misconfigurations before deployment through automated CI checks.
- Keep the lab relatively inexpensive, with an estimated cost of approximately USD 13.10 per month in `us-east-1`, under the assumptions documented in [docs/costs.md](docs/costs.md). Actual costs may vary.

## Repository structure

```text
.
|-- original/
|   `-- connecthealth_iac_sample.tf  # Original assignment reference
|-- terraform/
|   |-- versions.tf                  # Terraform/provider requirements and S3 backend
|   |-- providers.tf                 # Region and default tags
|   |-- variables.tf                 # Inputs and validation
|   |-- locals.tf                    # Naming and account data
|   |-- network.tf                   # VPC, subnet, IGW, routes, default SG lockdown
|   |-- security_groups.tf           # Web security group
|   |-- compute.tf                   # AMI lookup, EC2 and SSM instance role
|   |-- user_data.sh                 # Nginx installation and hardening
|   |-- s3.tf                        # Private app and logs buckets
|   |-- kms.tf                       # Customer-managed KMS key
|   |-- iam.tf                       # Developer access and least-privilege policies
|   |-- logging.tf                   # CloudTrail and VPC Flow Logs
|   |-- outputs.tf
|   |-- terraform.tfvars.example
|   `-- backend.hcl.example
|-- bootstrap/                       # One-time remote state bucket
|-- docs/
|   |-- architecture.md
|   |-- security-improvements.md
|   |-- stride.md
|   |-- deployment.md
|   |-- costs.md
|   `-- cleanup.md
|-- scripts/
|   `-- validate.sh                  # Run CI checks locally
|-- .github/
|   `-- workflows/
|       `-- terraform-ci.yml
|-- .checkov.yaml
|-- .tflint.hcl
`-- .gitignore
```

## Original versus improved

| Original configuration element | Main change |
|---|---|
| `provider "aws"` | Pinned versions, configurable region, default tags and encrypted remote state |
| `aws_s3_bucket.public_data` | Renamed to `app_data`: private, Block Public Access, ACLs disabled, versioning, SSE-KMS, access logging and TLS-only policy |
| `aws_instance.web_server` | Amazon Linux 2023 AMI, IMDSv2, encrypted gp3 volume, dedicated subnet and SSM instead of SSH |
| `aws_security_group.open_web` | Replaced by `web`: no inbound rules and outbound TCP 443 only |
| `aws_iam_user.developer` and `insecure_policy` | Replaced by an Identity Center permission set with a least-privilege policy and one-hour sessions; MFA-protected IAM role as fallback |

Full details: [docs/security-improvements.md](docs/security-improvements.md).

Architecture: [docs/architecture.md](docs/architecture.md).

Threat model: [docs/stride.md](docs/stride.md).

## Quick start

### 1. Validate locally

No AWS access or deployment credentials are required for local validation.

```bash
./scripts/validate.sh
```

### 2. Deploy the infrastructure

<blockquote>
**Warning:** Deployment creates billable AWS resources. The estimated cost is approximately USD 13.10 per month in `us-east-1`, under the assumptions in [docs/costs.md](docs/costs.md). This is an indicative estimate, not a guaranteed maximum. Review [docs/costs.md](docs/costs.md) and [docs/cleanup.md](docs/cleanup.md) before deploying.
</blockquote>

Create the remote state bucket:

```bash
cd bootstrap
terraform init
terraform plan -out=bootstrap.tfplan
```

Review the plan and apply only when you explicitly decide to deploy:

```bash
terraform apply bootstrap.tfplan
```

Generate the backend configuration:

```bash
terraform output -raw backend_config > ../terraform/backend.hcl
```

Initialize the main configuration:

```bash
cd ../terraform
cp terraform.tfvars.example terraform.tfvars
```

Edit the local `terraform.tfvars` file with your own configuration. If using IAM Identity Center, set `identity_center_user_email` to the appropriate user email address. Do not commit this local file.

Initialize Terraform and create a plan:

```bash
terraform init -backend-config=backend.hcl
terraform plan -out=main.tfplan
```

Review the plan carefully. Apply only when you explicitly decide to deploy:

```bash
terraform apply main.tfplan
```

Detailed instructions, including IAM Identity Center setup: [docs/deployment.md](docs/deployment.md).

Cleanup instructions: [docs/cleanup.md](docs/cleanup.md).

## Web application access

The EC2 instance has no inbound security group rules and does not expose the Nginx application directly to the internet.

Access the application through AWS Systems Manager port forwarding:

1. Wait until the EC2 instance is registered as an online managed node.
2. Run the command provided by the Terraform output `ssm_port_forward_command`.
3. Keep the SSM session open.
4. Open `http://localhost:8080` in your browser.

The SSM session uses an encrypted TLS connection to AWS Systems Manager. The application itself uses HTTP on port 80. See [docs/architecture.md](docs/architecture.md) for the networking details.

## CI security checks

`.github/workflows/terraform-ci.yml` runs on pull requests and pushes to `main`:

1. `terraform fmt -check`
2. `terraform init -backend=false` and `terraform validate` for the main and bootstrap configurations
3. TFLint with the AWS ruleset
4. Checkov and Trivy misconfiguration scans
5. A report-only Checkov scan of the original file for comparison

The workflow does not run `terraform apply` and does not require AWS deployment credentials. Deployment remains a separate, manual and reviewed process.

Security scanner exceptions are documented in the configuration and supporting documentation. Passing automated checks does not mean that the infrastructure is completely free of security risks.

## Lab limitations

- **No direct inbound web access.** The web security group has no ingress rules. The application is accessed through SSM port forwarding.
- **No application-level HTTPS.** Nginx serves HTTP on the forwarded connection. The SSM session itself is encrypted with TLS.
- **No real health data.** The application is a static demonstration and must not process patient information.
- **Public IPv4 address.** The instance uses a public IPv4 address for outbound connectivity to public AWS Systems Manager endpoints and package repositories. It is not directly accessible through inbound security group rules.
- **Limited availability.** The lab uses a single EC2 instance and does not provide production high availability.
- **Centralized logging.** Logs are stored in the same AWS account. Production should use a separate log-archive account.

The production-oriented HTTPS alternative, including an Application Load Balancer, ACM certificate and private application subnet, is documented in [docs/deployment.md](docs/deployment.md).
