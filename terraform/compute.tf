# Original: aws_instance.web_server (lines 13-20)
#   - placeholder AMI "ami-0abcdef1234567890" -> latest Amazon-owned Amazon Linux 2023 AMI
#   - t2.micro                                -> var.instance_type (default t3.micro)
#   - no subnet / security group              -> dedicated subnet, web security group attached
#   - IMDSv2 not enforced                     -> http_tokens = "required"
#   - root volume encryption not set          -> encrypted gp3 root volume
#   - no instance profile                     -> role limited to AWS Systems Manager (no SSH, no keys)
#   - tag Name = "InsecureWebServer"          -> descriptive name

data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-kernel-*-x86_64"]
  }

  filter {
    name   = "architecture"
    values = ["x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  filter {
    name   = "root-device-type"
    values = ["ebs"]
  }
}

# --- Instance role: only what the SSM Agent needs ----------------------------

data "aws_iam_policy_document" "ec2_assume_role" {
  statement {
    sid     = "EC2AssumeRole"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "web_server" {
  name               = "${local.name_prefix}-web-server"
  description        = "ConnectHealth web server: AWS Systems Manager access only"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json
}

resource "aws_iam_role_policy_attachment" "web_server_ssm" {
  role       = aws_iam_role.web_server.name
  policy_arn = "arn:${local.partition}:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "web_server" {
  name = "${local.name_prefix}-web-server"
  role = aws_iam_role.web_server.name
}

# --- Web server ----------------------------------------------------------------

# trivy:ignore:AVD-AWS-0009 Public IPv4 is required for SSM without a NAT gateway or VPC endpoints (lab design).
resource "aws_instance" "web_server" {
  #checkov:skip=CKV_AWS_88:Lab design. The public IPv4 address lets the SSM Agent reach the public Systems Manager endpoints without a NAT gateway or VPC endpoints. The instance has no inbound security group rules; application access uses SSM port forwarding.
  #checkov:skip=CKV_AWS_126:Detailed (1-minute) monitoring is a paid feature; basic 5-minute metrics are sufficient for the lab.
  ami                         = data.aws_ami.al2023.id
  instance_type               = var.instance_type
  subnet_id                   = aws_subnet.public.id
  vpc_security_group_ids      = [aws_security_group.web.id]
  associate_public_ip_address = true
  iam_instance_profile        = aws_iam_instance_profile.web_server.name
  ebs_optimized               = true
  monitoring                  = false

  user_data                   = file("${path.module}/user_data.sh")
  user_data_replace_on_change = true

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required" # IMDSv2 only
    http_put_response_hop_limit = 1
    instance_metadata_tags      = "disabled"
  }

  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.root_volume_size_gb
    encrypted             = true
    delete_on_termination = true
  }

  tags = {
    Name = "${local.name_prefix}-web-server"
  }

  lifecycle {
    # A newer AMI is published regularly; do not replace the running instance
    # automatically. Remove this to roll onto the latest AMI deliberately.
    ignore_changes = [ami]
  }

  # The SSM policy must be attached before the agent first registers.
  depends_on = [aws_iam_role_policy_attachment.web_server_ssm]
}
