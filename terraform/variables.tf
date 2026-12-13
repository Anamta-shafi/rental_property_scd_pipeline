variable "my_ip" {
  description = <<-EOT
    Your public IP address, used to restrict SSH access to only you.
    Find it with: curl ifconfig.me
    No default on purpose -- you must set this, since it's specific to you
    and will change if your ISP assigns a new IP.
  EOT
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type. Needs enough RAM for Postgres + 4 Airflow containers."
  type        = string
  default     = "t3.micro"
}

variable "s3_key_prefix" {
  description = "Key prefix the Airflow DAG uploads snapshot CSVs under. Must match S3_KEY_PREFIX in the project's .env."
  type        = string
  default     = "rental_property_snapshots"
}

variable "snapshot_retention_days" {
  description = "Days to retain snapshot objects before automatic expiration. Set to 0 to disable."
  type        = number
  default     = 90
}
