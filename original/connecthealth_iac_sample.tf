
# connecthealth_iac_sample.tf

provider "aws" {
  region = "us-east-1"
}

resource "aws_s3_bucket" "public_data" {
  bucket = "connecthealth-public-data"
  acl    = "public-read"
}

resource "aws_instance" "web_server" {
  ami           = "ami-0abcdef1234567890"
  instance_type = "t2.micro"

  tags = {
    Name = "InsecureWebServer"
  }
}

resource "aws_security_group" "open_web" {
  name        = "open_web_access"
  description = "..."
  ingress {
    from_port   = 0
    to_port     = 65535
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_iam_user" "developer" {
  name = "dev_user"
  path = "/"
}

resource "aws_iam_user_policy" "insecure_policy" {
  name = "full_access_policy"
  user = aws_iam_user.developer.name

  policy = jsonencode({
    Version = "2012-10-17",
    Statement = [{
      Action = "*",
      Effect = "Allow",
      Resource = "*"
    }]
  })
}
