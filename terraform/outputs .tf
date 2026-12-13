output "bucket_name" {
  description = "S3 bucket name -- copy into .env as S3_BUCKET_NAME"
  value       = aws_s3_bucket.scd_bucket.bucket
}

output "s3_key_prefix" {
  description = "S3 key prefix -- copy into .env as S3_KEY_PREFIX"
  value       = var.s3_key_prefix
}

output "instance_public_ip" {
  description = "Public IP of the EC2 instance -- use this to SSH in and to reach the Airflow UI"
  value       = aws_instance.scd_ec2.public_ip
}

output "ssh_command" {
  description = "Ready-to-run SSH command"
  value       = "ssh -i ${local_file.ec2_private_key.filename} ubuntu@${aws_instance.scd_ec2.public_ip}"
}

output "airflow_ui_url" {
  description = "Airflow UI, once the docker compose stack is up on the instance"
  value       = "http://${aws_instance.scd_ec2.public_ip}:8080"
}

output "iam_role_name" {
  description = "IAM role attached to the instance -- boto3 in the DAG uses this automatically, no static keys needed"
  value       = aws_iam_role.ec2_role.name
}
