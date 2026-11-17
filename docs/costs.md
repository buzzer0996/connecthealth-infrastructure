
# Cost breakdown

Estimated monthly cost of the default lab configuration in **us-east-1**,
assuming on-demand pricing, 730 hours per month and light lab usage.

These figures are indicative, not a quote or a guarantee. AWS prices can
change and vary by region. Confirm the current prices with the
[AWS Pricing Calculator](https://calculator.aws/) before deploying.

| Item | Resource | Pricing assumption | Estimated USD / month |
|---|---|---|---:|
| EC2 instance | `aws_instance.web_server` (`t3.micro`, Linux) | Approximately USD 0.0104 per hour | 7.59 |
| Public IPv4 address | Public IP of the web server | USD 0.005 per hour | 3.65 |
| EBS root volume | 8 GiB gp3, encrypted | Approximately USD 0.08 per GiB-month | 0.64 |
| KMS customer-managed key | `aws_kms_key.main` | USD 1.00 per key-month, plus API requests | ~1.00 |
| S3 storage and requests | App data, logs and state buckets | Usage-dependent; approximately USD 0.023 per GB-month for S3 Standard storage | < 0.10 |
| CloudTrail | First copy of management events | No additional event-copy charge when eligible | 0.00 |
| VPC Flow Logs | Delivered to S3 | Usage-dependent ingestion and storage charges | < 0.10 |
| IAM, Identity Center, Organizations | Developer access | No additional charge for the features used in this lab | 0.00 |
| VPC, subnet, IGW, route table, security groups | Network | No hourly charge for these resources | 0.00 |
| Data transfer out | Light test traffic | Subject to applicable AWS data transfer allowances and pricing | 0.00 assumed |

**Estimated total: approximately USD 13.10 per month.**

## Important billing notes

- **Free Tier and credits.** The instance or other services may be covered by
  eligible AWS Free Tier benefits or account credits. Eligibility depends on
  the account and current AWS terms. Check the Billing console rather than
  assuming the resources are free.
- **CloudTrail.** The first copy of management events delivered by a trail is
  generally free. Additional copies and optional data events can incur charges.
  S3 storage and requests for the delivered log files may also be billed.
- **VPC Flow Logs.** Charges depend on the amount of log data delivered and
  stored. The estimate assumes very low traffic.
- **KMS.** The customer-managed key has a monthly key charge. API requests
  can generate additional costs.
- **S3.** Actual charges depend on stored data, requests, lifecycle activity
  and log volume.
- **Stopped instance.** Stopping the EC2 instance removes its running compute
  charge. EBS storage and the customer-managed KMS key continue to incur
  charges. Public IPv4 billing must also be checked separately.
- **Session Manager.** Standard Session Manager usage does not add a separate
  hourly session charge, but related data transfer and other AWS services
  remain subject to their normal pricing.
- **Excluded costs.** Taxes, optional services, snapshots, additional data
  transfer, support plans and unexpected traffic are not included.

## Resources deliberately not deployed

The low-cost lab avoids several resources that would increase monthly costs:

- NAT gateway: approximately USD 32+ per month, before data processing.
- Application Load Balancer: approximately USD 16+ per month, before usage.
- Interface VPC endpoints: approximately USD 7 each per month per AZ, before
  data processing.
- GuardDuty and AWS Config.
- CloudWatch Logs ingestion and storage for CloudTrail.

For a production-oriented HTTPS alternative, see
[deployment.md](deployment.md#https-production-alternative).

## Budget recommendation

Create an AWS Budget before deploying. For example, configure a monthly
budget of USD 20 with email notifications at 50% and 100%.

A budget notification is an alert, not a spending limit. Continue monitoring
actual usage in the AWS Billing console.
