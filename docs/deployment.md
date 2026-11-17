
# Local validation and AWS deployment

> Deploying creates billable AWS resources (see [costs.md](costs.md)).
> Read [cleanup.md](cleanup.md) before you start.

## 1. Prerequisites

| Tool | Version | Used for |
|---|---|---|
| Terraform | 1.11 or later (CI uses 1.14) | `fmt`, `validate`, `plan`, `apply` |
| AWS CLI | v2 | `aws sso login`, checks, Session Manager |
| Session Manager plugin | latest | `aws ssm start-session` |
| TFLint, Checkov, Trivy | latest | Local security checks (optional; CI runs them) |

On macOS: `brew install terraform awscli tflint checkov trivy` and
`brew install --cask session-manager-plugin`.

**Credentials.** Never put credentials in Terraform files or in Git.
Sign in with IAM Identity Center (`aws configure sso`, then
`aws sso login --profile <profile>` and `export AWS_PROFILE=<profile>`).
Terraform picks them up from the standard AWS credential chain.

## 2. Local validation (no AWS access needed)

```bash
./scripts/validate.sh
```

This runs `terraform fmt -check`, `terraform init -backend=false` +
`terraform validate` for `terraform/` and `bootstrap/`, TFLint, Checkov and
Trivy, skipping any tool that is not installed. The same checks run in
GitHub Actions (`.github/workflows/terraform-ci.yml`) on every pull request.
To see why the original file failed, run
`checkov -f original/connecthealth_iac_sample.tf` (it is excluded from the CI gate).
At the time of writing, Checkov reports 30 failed checks for the original file
and 0 failed checks (20 documented skips) for this repository.

## 3. Developer access prerequisites

**Option 1, IAM Identity Center (default, recommended).**

Permission sets need an IAM Identity Center organization instance:

1. In the AWS console, create an organization in AWS Organizations.
2. Enable IAM Identity Center in the management account and configure the
   appropriate region for the Identity Center resources.
3. Create or select a user in IAM Identity Center.
4. Set `identity_center_user_email` to that user's email address in your
   local, git-ignored `terraform.tfvars` file.

Do not put a real email address in the example file or commit local
configuration files.

Permission sets can only be managed from the management account or a
delegated administrator account. For this single-account lab, deploy from the
management account. In production, run workloads in a separate member
account and assign the permission set there.

**Option 2, IAM role (fallback).**

If you cannot use AWS Organizations, set
`developer_access_mode = "iam_role"` and list existing IAM principals in
`developer_trusted_principal_arns`. They can assume the role only with MFA,
for at most one hour.

## 4. Create the state bucket (once)

```bash
cd bootstrap
terraform init
terraform plan -out=bootstrap.tfplan
# review the plan, then, only when you decide to deploy:
terraform apply bootstrap.tfplan
terraform output -raw backend_config > ../terraform/backend.hcl
```

The bootstrap state stays in `bootstrap/terraform.tfstate` (git-ignored).
Keep it: you need it to delete the state bucket later.

## 5. Plan and apply the main configuration

```bash
cd ../terraform
cp terraform.tfvars.example terraform.tfvars
# Set your local values, including identity_center_user_email if applicable.
terraform init -backend-config=backend.hcl
terraform plan -out=main.tfplan
```

Review the plan. Apply only when you have decided to deploy:

```bash
terraform apply main.tfplan
```

## 6. Test access through Session Manager

Wait until the EC2 instance is registered as an online managed node in
AWS Systems Manager.

Start the port forwarding session:

```bash
terraform output -raw ssm_port_forward_command
```

Copy and execute the command printed by Terraform. Keep the session open.

Then, in your browser, visit:

```text
http://localhost:8080
```

The browser connection is forwarded through AWS Systems Manager to port 80
on the EC2 instance. No inbound security group rules or SSH access are needed.

The SSM Agent may take a few minutes after launch to register. The AWS CLI,
Session Manager plugin, and appropriate IAM permissions are required.

## HTTP on port 80: lab limitations

The application uses HTTP between the local browser and the SSM forwarding
endpoint, and HTTP between the SSM Agent's local connection and Nginx.
The SSM session itself uses an encrypted TLS connection to AWS Systems Manager.

This is a demonstration environment only. It is **not** acceptable for
production or real health data:

- **No application-level HTTPS.** The demo Nginx endpoint does not configure
  its own TLS certificate.
- **No real health data.** The page served by `user_data.sh` is static demo
  content and must not be used to process patient information.
- **Limited availability.** The lab uses a single EC2 instance and does not
  provide production high availability.

## HTTPS production alternative

For production, keep the same code structure and change the network edge:

1. Register a domain and request a public certificate in AWS Certificate Manager.
2. Add two public subnets in different AZs and an Application Load Balancer
   with an HTTPS (443) listener using that certificate, a TLS 1.2+ security
   policy and an HTTP-to-HTTPS redirect. Optionally attach AWS WAF.
3. Move the web server to a private subnet with no public IP. Its security
   group allows port 80 **only from the ALB's security group**.
4. Give the private subnet a path to SSM: interface VPC endpoints for `ssm`,
   `ssmmessages` and `ec2messages` (plus an S3 gateway endpoint), or a
   NAT gateway.
5. Use an Auto Scaling group across at least two AZs instead of a single instance.

Indicative extra cost in us-east-1: ALB about USD 16+ per month plus usage;
each interface endpoint about USD 7 per month per AZ; a NAT gateway about
USD 32 per month plus data processing.
