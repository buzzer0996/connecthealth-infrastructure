
# Cleanup: destroying all resources safely

Destroy the main configuration first and the state bucket last: the main
configuration's Terraform state is stored in that bucket.

> **Warning:** `force_destroy` permanently deletes every object and every
> previous version in a bucket. Download anything you want to keep first.

## 1. Verify the AWS account and credentials

Before running any destructive command, verify that the AWS CLI is using
the intended account and profile:

```bash
aws sts get-caller-identity
aws configure list
```

Confirm that the returned account and identity are the ones you intend to
use for this lab. Do not continue if they are unexpected.

Use the same AWS profile and region that were used to deploy the project.

## 2. Main configuration (`terraform/`)

The app and logs buckets are versioned. Terraform cannot empty them
automatically during destroy unless `force_destroy` is enabled. This is
deliberate protection.

If you want to preserve data, back up the current objects first:

```bash
cd terraform

aws s3 sync "s3://$(terraform output -raw logs_bucket_name)" ./logs-backup
aws s3 sync "s3://$(terraform output -raw app_data_bucket_name)" ./data-backup
```

**Important:** `aws s3 sync` copies current visible objects. It does not
preserve all previous versions or delete markers in versioned buckets.
If historical versions must be retained, download or back them up separately
before proceeding.

### 2.1 Enable bucket deletion

```bash
terraform plan -var="force_destroy_buckets=true" -out=cleanup.tfplan
```

Review the plan. It should show only the intended changes to the
`force_destroy` settings of the project-managed buckets.

Apply only after confirming the plan:

```bash
terraform apply cleanup.tfplan
```

### 2.2 Destroy the main configuration

```bash
terraform plan -destroy -var="force_destroy_buckets=true" -out=destroy.tfplan
```

Review every resource in the destruction plan. Confirm that all resources
belong to this project and that no unrelated infrastructure is included.

Apply only after confirming the plan:

```bash
terraform apply destroy.tfplan
```

### What happens during destroy

- The CloudTrail trail and VPC flow log are removed as part of the
  configuration cleanup.
- The EC2 instance and its encrypted EBS volume are terminated.
- The project-managed app and logs buckets are deleted, including their
  stored objects and previous versions when `force_destroy` is enabled.
- The KMS key is scheduled for deletion after
  `kms_deletion_window_days` (default 7). Until then, deletion can be
  cancelled with `aws kms cancel-key-deletion`. Data encrypted with the key
  cannot be decrypted after the key is permanently deleted.
- The project-managed Identity Center permission set and assignment are
  removed. The Identity Center instance and AWS Organization are not
  deleted. Do not remove shared Identity Center resources that are used
  by other projects or users.

## 3. State bucket (`bootstrap/`)

Only proceed after the main configuration has been destroyed successfully.

The bootstrap configuration manages the remote state bucket. Its own
Terraform state is stored locally in `bootstrap/terraform.tfstate`.

```bash
cd ../bootstrap

terraform plan -var="force_destroy=true" -out=cleanup.tfplan
```

Review the plan and confirm that it changes only the intended
`force_destroy` setting.

```bash
terraform apply cleanup.tfplan

terraform plan -destroy -var="force_destroy=true" -out=destroy.tfplan
```

Review the destruction plan carefully. Confirm that it contains only
resources managed by this project's bootstrap configuration.

```bash
terraform apply destroy.tfplan
```

After successful destruction, remove the local bootstrap state and the
generated backend configuration:

```bash
rm -f terraform.tfstate terraform.tfstate.backup ../terraform/backend.hcl
```

Keep any backups you created outside the repository until you have verified
that they are no longer needed.

## 4. Verify cleanup

Use the AWS CLI to check for remaining resources tagged with the project name:

```bash
REGION=us-east-1   # Replace with your aws_region

aws resourcegroupstaggingapi get-resources --region "$REGION" \
  --tag-filters Key=Project,Values=connecthealth \
  --query 'ResourceTagMappingList[].ResourceARN'

aws ec2 describe-instances --region "$REGION" \
  --filters Name=tag:Project,Values=connecthealth Name=instance-state-name,Values=pending,running,stopping,stopped \
  --query 'Reservations[].Instances[].InstanceId'
```

You can also check for project bucket names:

```bash
aws s3 ls | grep connecthealth
```

These checks are not exhaustive. Some resources may not support resource
tagging, and deleted resources can remain visible temporarily in billing
or inventory views.

The KMS key may remain in `PendingDeletion` until its scheduled deletion
date. Check AWS Billing and Cost Explorer after cleanup to confirm that
charges have stopped.

## If something goes wrong

- **Destroy stops on a bucket:** confirm that the `force_destroy` change
  was applied. If necessary, empty the bucket using the S3 console,
  including all object versions and delete markers, then retry the destroy.
- **State lock error:** make sure no other Terraform run is active. Remove
  a stale lock only if you are certain that no other run is using it:
  `terraform force-unlock <LOCK_ID>`.
- **Lost bootstrap state:** do not recreate or delete infrastructure
  blindly. First identify the state bucket and verify which resources
  still exist. If the state bucket must be deleted manually, empty it
  including all versions before deleting it.
