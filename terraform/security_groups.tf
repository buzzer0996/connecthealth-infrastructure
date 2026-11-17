
# trivy:ignore:AVD-AWS-0104 Egress limited to TCP 443 for SSM and package updates.
resource "aws_security_group" "web" {
  name        = "${local.name_prefix}-web"
  description = "ConnectHealth web server: no inbound access; administration through SSM"
  vpc_id      = aws_vpc.main.id

  # No ingress rules: web access will use SSM port forwarding.

  #checkov:skip=CKV_AWS_382:Egress is limited to TCP 443. The public SSM endpoints and Amazon Linux repositories have no fixed IP ranges, and the lab avoids paid VPC endpoints.
  egress {
    description = "HTTPS to AWS Systems Manager endpoints and Amazon Linux package repositories"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${local.name_prefix}-web-sg"
  }
}
