output "logs_bucket_name" {
  value       = aws_s3_bucket.logs.id
  description = "Name of the Loki logs S3 bucket"
}

output "logs_bucket_arn" {
  value       = aws_s3_bucket.logs.arn
  description = "ARN of the Loki logs S3 bucket"
}

output "rules_bucket_name" {
  value       = aws_s3_bucket.rules.id
  description = "Name of the Loki rules S3 bucket"
}

output "rules_bucket_arn" {
  value       = aws_s3_bucket.rules.arn
  description = "ARN of the Loki rules S3 bucket"
}

output "admin_bucket_name" {
  value       = aws_s3_bucket.admin.id
  description = "Name of the Loki admin S3 bucket"
}

output "admin_bucket_arn" {
  value       = aws_s3_bucket.admin.arn
  description = "ARN of the Loki admin S3 bucket"
}

output "iam_role_arn" {
  value       = aws_iam_role.loki.arn
  description = "ARN of the Loki IAM role for IRSA"
}

output "iam_role_name" {
  value       = aws_iam_role.loki.name
  description = "Name of the Loki IAM role"
}

output "dns_hostnames" {
  value = {
    logs  = var.enable_dns && var.dns_hostnames.logs != "" ? var.dns_hostnames.logs : null
    rules = var.enable_dns && var.dns_hostnames.rules != "" ? var.dns_hostnames.rules : null
    admin = var.enable_dns && var.dns_hostnames.admin != "" ? var.dns_hostnames.admin : null
  }
  description = "DNS hostnames for Loki buckets (if enabled)"
}
