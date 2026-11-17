# New resources. The original instance had no subnet or VPC settings and was
# launched into the default VPC. A dedicated VPC gives explicit control over
# routing and segmentation.
#
# Lab design (cost-aware): one public subnet with an internet gateway and no
# NAT gateway or VPC endpoints. The web server receives a public IPv4 address
# so that it can reach the public AWS Systems Manager endpoints over HTTPS
# (see docs/architecture.md). The web server has no inbound security
# group rules. Application access is provided through SSM port forwarding;
# there is no SSH access.

resource "aws_vpc" "main" {
  cidr_block = var.vpc_cidr

  # Required so the instance can resolve the regional SSM endpoints.
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${local.name_prefix}-vpc"
  }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-igw"
  }
}

resource "aws_subnet" "public" {
  vpc_id            = aws_vpc.main.id
  cidr_block        = var.public_subnet_cidr
  availability_zone = local.availability_zone

  # Public IPs are not assigned automatically; only the web server requests one.
  map_public_ip_on_launch = false

  tags = {
    Name = "${local.name_prefix}-public-${local.availability_zone}"
    Tier = "public"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = {
    Name = "${local.name_prefix}-public-rt"
  }
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# Removes every rule from the VPC's default security group, so that nothing
# can silently fall back to it (which is what happened to the original
# instance when open_web was never attached).
resource "aws_default_security_group" "default" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name = "${local.name_prefix}-default-sg-locked"
  }
}
