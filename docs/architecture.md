# Architecture

The improved configuration keeps the five resources of the original
`connecthealth_iac_sample.tf` (provider, S3 bucket, EC2 web server, security
group, developer access) and adds what is needed to make them secure
and functional.

```mermaid
flowchart LR
    dev["Developer<br/>IAM Identity Center<br/>1-hour session"]
    local["Browser<br/>http://localhost:8080"]

    subgraph aws["AWS account (var.aws_region, default us-east-1)"]
        ssm["AWS Systems Manager<br/>public regional endpoints"]

        subgraph vpc["VPC 10.20.0.0/16"]
            igw["Internet gateway"]
            subgraph subnet["Public subnet 10.20.1.0/24"]
                ec2["web_server<br/>Amazon Linux 2023, nginx<br/>IMDSv2 required, encrypted gp3<br/>instance role: SSM only"]
            end
            sg["Security group 'web'<br/>in: no ingress rules<br/>out: TCP 443 only"]
            dsg["Default security group<br/>(all rules removed)"]
        end

        app[("app_data bucket<br/>private, versioned<br/>SSE-KMS, TLS only")]
        kms["KMS key<br/>(rotation enabled)"]
        trail["CloudTrail<br/>multi-region, validated"]
        logs[("logs bucket<br/>CloudTrail, flow logs,<br/>S3 access logs")]
    end

    dev -- "SSM port forwarding" --> ssm
    local -- "Local TCP 8080 tunnel" --> dev
    ec2 -- "HTTPS 443 outbound<br/>(SSM Agent)" --> igw
    igw -- "HTTPS 443" --> ssm
    sg -.-> ec2
    dev -- "S3 read/write (scoped)" --> app
    app -. "encrypted with" .-> kms
    app -- "server access logs" --> logs
    vpc -- "VPC flow logs" --> logs
    trail -- "log files (KMS)" --> logs