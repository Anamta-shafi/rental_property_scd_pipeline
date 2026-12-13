############################################
# CURRENT AWS ACCOUNT (used for a globally-unique bucket name)
############################################

data "aws_caller_identity" "current" {}

############################################
# S3 BUCKET
############################################

resource "aws_s3_bucket" "scd_bucket" {
  bucket = "scd-property-pipeline-${data.aws_caller_identity.current.account_id}"

  tags = {
    Name        = "SCD Property Pipeline"
    Environment = "Dev"
    Project     = "Terraform-Airflow-Snowflake"
  }
}

# This bucket holds pipeline data only -- never meant to be public.
resource "aws_s3_bucket_public_access_block" "scd_bucket" {
  bucket = aws_s3_bucket.scd_bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "scd_bucket" {
  bucket = aws_s3_bucket.scd_bucket.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "scd_bucket" {
  bucket = aws_s3_bucket.scd_bucket.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# A snapshot lands every 2 minutes forever -- expire old ones so the bucket
# doesn't grow unbounded. Set snapshot_retention_days to 0 to disable.
resource "aws_s3_bucket_lifecycle_configuration" "scd_bucket" {
  count  = var.snapshot_retention_days > 0 ? 1 : 0
  bucket = aws_s3_bucket.scd_bucket.id

  rule {
    id     = "expire-old-snapshots"
    status = "Enabled"

    filter {
      prefix = "${var.s3_key_prefix}/"
    }

    expiration {
      days = var.snapshot_retention_days
    }

    noncurrent_version_expiration {
      noncurrent_days = var.snapshot_retention_days
    }
  }
}

############################################
# S3 FOLDERS
#
# "rental_property_snapshots/" is where the Airflow DAG's boto3 upload
# actually lands files (must match S3_KEY_PREFIX in .env). processed/ and
# archive/ are placeholders for later pipeline stages once Snowpipe/SCD
# processing exists.
############################################

resource "aws_s3_object" "landing_folder" {
  bucket = aws_s3_bucket.scd_bucket.id
  key    = "${var.s3_key_prefix}/"
}

resource "aws_s3_object" "processed_folder" {
  bucket = aws_s3_bucket.scd_bucket.id
  key    = "processed/"
}

resource "aws_s3_object" "archive_folder" {
  bucket = aws_s3_bucket.scd_bucket.id
  key    = "archive/"
}

############################################
# DEFAULT VPC
############################################

data "aws_vpc" "default" {
  default = true
}

############################################
# DEFAULT SUBNET
############################################

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

############################################
# UBUNTU 24.04 AMI
############################################

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical's official AWS account ID

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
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

############################################
# IAM ROLE FOR EC2
############################################

resource "aws_iam_role" "ec2_role" {
  name = "scd-pipeline-ec2-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Effect = "Allow"

        Principal = {
          Service = "ec2.amazonaws.com"
        }

        Action = "sts:AssumeRole"
      }
    ]
  })

  tags = {
    Name    = "SCD Pipeline EC2 Role"
    Project = "SCD Pipeline"
  }
}

############################################
# IAM POLICY FOR S3
#
# Least-privilege: only this bucket, only the actions the DAG's boto3
# upload actually needs. This is what makes AWS_ACCESS_KEY_ID/
# AWS_SECRET_ACCESS_KEY unnecessary in .env once running on this instance --
# boto3 automatically picks up temporary credentials from this role via the
# instance metadata service.
############################################

resource "aws_iam_role_policy" "s3_access" {
  name = "scd-pipeline-s3-access"
  role = aws_iam_role.ec2_role.id

  policy = jsonencode({
    Version = "2012-10-17"

    Statement = [
      {
        Effect = "Allow"

        Action = [
          "s3:ListBucket"
        ]

        Resource = aws_s3_bucket.scd_bucket.arn
      },

      {
        Effect = "Allow"

        Action = [
          "s3:GetObject",
          "s3:PutObject"
        ]

        Resource = "${aws_s3_bucket.scd_bucket.arn}/*"
      }
    ]
  })
}

############################################
# IAM INSTANCE PROFILE
############################################

resource "aws_iam_instance_profile" "ec2_profile" {
  name = "scd-pipeline-ec2-profile"
  role = aws_iam_role.ec2_role.name
}

############################################
# SECURITY GROUP
############################################

resource "aws_security_group" "scd_ec2_sg" {
  name        = "scd-pipeline-ec2-sg"
  description = "Security group for SCD pipeline EC2"
  vpc_id      = data.aws_vpc.default.id

  # SSH - only from your public IP
  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"

    cidr_blocks = ["${var.my_ip}/32"]
  }

  # Airflow Webserver
  ingress {
    description = "Airflow Webserver"
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"

    cidr_blocks = ["0.0.0.0/0"]
  }

  # Outbound traffic
  egress {
    from_port = 0
    to_port   = 0
    protocol  = "-1"

    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name    = "SCD Pipeline EC2 Security Group"
    Project = "SCD Pipeline"
  }
}

############################################
# SSH KEY
############################################

resource "tls_private_key" "ec2_key" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

############################################
# REGISTER SSH KEY IN AWS
############################################

resource "aws_key_pair" "ec2_key" {
  key_name   = "scd-pipeline-ec2-key"
  public_key = tls_private_key.ec2_key.public_key_openssh
}

############################################
# SAVE PRIVATE KEY LOCALLY
############################################

resource "local_file" "ec2_private_key" {
  content         = tls_private_key.ec2_key.private_key_pem
  filename        = "${path.module}/scd-pipeline-ec2-key.pem"
  file_permission = "0600"
}

############################################
# EC2 INSTANCE
############################################

resource "aws_instance" "scd_ec2" {

  # Latest Ubuntu 24.04 LTS AMI -- default SSH user is "ubuntu"
  ami = data.aws_ami.ubuntu.id

  # EC2 instance type
  instance_type = var.instance_type

  # Default subnet
  subnet_id = data.aws_subnets.default.ids[0]

  # Explicit, rather than relying on the subnet's default setting, so this
  # works the same regardless of which default subnet gets picked.
  associate_public_ip_address = true

  # SSH key
  key_name = aws_key_pair.ec2_key.key_name

  # IAM role -- gives boto3 inside Docker automatic, temporary S3 credentials
  iam_instance_profile = aws_iam_instance_profile.ec2_profile.name

  # Security group
  vpc_security_group_ids = [
    aws_security_group.scd_ec2_sg.id
  ]

  # Root disk
  root_block_device {
    volume_size = 30
    volume_type = "gp3"
  }

  tags = {
    Name        = "SCD-Pipeline-EC2"
    Environment = "Dev"
    Project     = "Terraform-Airflow-Snowflake"
  }
}
