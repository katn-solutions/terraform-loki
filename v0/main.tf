# Local variables
locals {
  logs_bucket_name  = "${var.organization}-loki-logs-${var.cluster_name}-${var.environment}"
  rules_bucket_name = "${var.organization}-loki-rules-${var.cluster_name}-${var.environment}"
  admin_bucket_name = "${var.organization}-loki-admin-${var.cluster_name}-${var.environment}"
  iam_role_name     = "${var.organization}-loki-${var.cluster_name}-${var.environment}"

  # Combine primary service account with additional ones
  all_service_accounts = concat(
    [{
      namespace = var.service_account_namespace
      name      = var.service_account_name
    }],
    var.additional_service_accounts
  )

  common_tags = merge(
    {
      Organization = var.organization
      Cluster      = var.cluster_name
      Environment  = var.environment
      Service      = "loki"
    },
    var.tags
  )
}

# S3 Bucket - Logs
resource "aws_s3_bucket" "logs" {
  bucket = local.logs_bucket_name
  tags   = merge(local.common_tags, { BucketType = "logs" })
}

# S3 Bucket - Rules
resource "aws_s3_bucket" "rules" {
  bucket = local.rules_bucket_name
  tags   = merge(local.common_tags, { BucketType = "rules" })
}

# S3 Bucket - Admin
resource "aws_s3_bucket" "admin" {
  bucket = local.admin_bucket_name
  tags   = merge(local.common_tags, { BucketType = "admin" })
}

# S3 Bucket Encryption - Logs
resource "aws_s3_bucket_server_side_encryption_configuration" "logs" {
  count  = var.enable_encryption ? 1 : 0
  bucket = aws_s3_bucket.logs.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# S3 Bucket Encryption - Rules
resource "aws_s3_bucket_server_side_encryption_configuration" "rules" {
  count  = var.enable_encryption ? 1 : 0
  bucket = aws_s3_bucket.rules.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# S3 Bucket Encryption - Admin
resource "aws_s3_bucket_server_side_encryption_configuration" "admin" {
  count  = var.enable_encryption ? 1 : 0
  bucket = aws_s3_bucket.admin.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

# S3 Bucket Public Access Block - Logs
resource "aws_s3_bucket_public_access_block" "logs" {
  bucket = aws_s3_bucket.logs.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# S3 Bucket Public Access Block - Rules
resource "aws_s3_bucket_public_access_block" "rules" {
  bucket = aws_s3_bucket.rules.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# S3 Bucket Public Access Block - Admin
resource "aws_s3_bucket_public_access_block" "admin" {
  bucket = aws_s3_bucket.admin.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# S3 Lifecycle Configuration - Logs
resource "aws_s3_bucket_lifecycle_configuration" "logs" {
  bucket = aws_s3_bucket.logs.id

  rule {
    id     = "expire-logs"
    status = "Enabled"

    filter {}

    expiration {
      days = var.lifecycle_retention_days
    }
  }
}

# S3 Lifecycle Configuration - Rules (optional)
resource "aws_s3_bucket_lifecycle_configuration" "rules" {
  count  = var.enable_lifecycle_rules_bucket ? 1 : 0
  bucket = aws_s3_bucket.rules.id

  rule {
    id     = "expire-rules"
    status = "Enabled"

    filter {}

    expiration {
      days = var.lifecycle_retention_days
    }
  }
}

# S3 Lifecycle Configuration - Admin (optional)
resource "aws_s3_bucket_lifecycle_configuration" "admin" {
  count  = var.enable_lifecycle_admin_bucket ? 1 : 0
  bucket = aws_s3_bucket.admin.id

  rule {
    id     = "expire-admin"
    status = "Enabled"

    filter {}

    expiration {
      days = var.lifecycle_retention_days
    }
  }
}

# IAM Role for Loki (with IRSA)
resource "aws_iam_role" "loki" {
  name = local.iam_role_name
  tags = local.common_tags

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      for sa in local.all_service_accounts : {
        Effect = "Allow"
        Principal = {
          Federated = var.oidc_provider_arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "${var.oidc_provider_url}:sub" = "system:serviceaccount:${sa.namespace}:${sa.name}"
            "${var.oidc_provider_url}:aud" = "sts.amazonaws.com"
          }
        }
      }
    ]
  })
}

# IAM Policy for Loki (access to all 3 buckets)
resource "aws_iam_policy" "loki" {
  name = "${local.iam_role_name}-policy"
  tags = local.common_tags

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:ListBucket",
          "s3:GetObject",
          "s3:DeleteObject",
          "s3:PutObject",
          "s3:CreateBucket",
          "s3:DeleteBucket"
        ]
        Resource = [
          aws_s3_bucket.logs.arn,
          "${aws_s3_bucket.logs.arn}/*",
          aws_s3_bucket.rules.arn,
          "${aws_s3_bucket.rules.arn}/*",
          aws_s3_bucket.admin.arn,
          "${aws_s3_bucket.admin.arn}/*"
        ]
      }
    ]
  })
}

# IAM Role Policy Attachment
resource "aws_iam_role_policy_attachment" "loki" {
  policy_arn = aws_iam_policy.loki.arn
  role       = aws_iam_role.loki.name
}

# DNS - Cloudflare - Logs
resource "cloudflare_record" "logs" {
  count   = var.enable_dns && var.dns_provider == "cloudflare" && var.dns_hostnames.logs != "" ? 1 : 0
  zone_id = var.dns_zone_id
  type    = "CNAME"
  name    = var.dns_hostnames.logs
  value   = aws_s3_bucket.logs.bucket_regional_domain_name
  proxied = false
  ttl     = 60
}

# DNS - Cloudflare - Rules
resource "cloudflare_record" "rules" {
  count   = var.enable_dns && var.dns_provider == "cloudflare" && var.dns_hostnames.rules != "" ? 1 : 0
  zone_id = var.dns_zone_id
  type    = "CNAME"
  name    = var.dns_hostnames.rules
  value   = aws_s3_bucket.rules.bucket_regional_domain_name
  proxied = false
  ttl     = 60
}

# DNS - Cloudflare - Admin
resource "cloudflare_record" "admin" {
  count   = var.enable_dns && var.dns_provider == "cloudflare" && var.dns_hostnames.admin != "" ? 1 : 0
  zone_id = var.dns_zone_id
  type    = "CNAME"
  name    = var.dns_hostnames.admin
  value   = aws_s3_bucket.admin.bucket_regional_domain_name
  proxied = false
  ttl     = 60
}

# DNS - Route53 - Logs
resource "aws_route53_record" "logs" {
  count   = var.enable_dns && var.dns_provider == "route53" && var.dns_hostnames.logs != "" ? 1 : 0
  zone_id = var.dns_zone_id
  name    = var.dns_hostnames.logs
  type    = "CNAME"
  ttl     = 60
  records = [aws_s3_bucket.logs.bucket_regional_domain_name]
}

# DNS - Route53 - Rules
resource "aws_route53_record" "rules" {
  count   = var.enable_dns && var.dns_provider == "route53" && var.dns_hostnames.rules != "" ? 1 : 0
  zone_id = var.dns_zone_id
  name    = var.dns_hostnames.rules
  type    = "CNAME"
  ttl     = 60
  records = [aws_s3_bucket.rules.bucket_regional_domain_name]
}

# DNS - Route53 - Admin
resource "aws_route53_record" "admin" {
  count   = var.enable_dns && var.dns_provider == "route53" && var.dns_hostnames.admin != "" ? 1 : 0
  zone_id = var.dns_zone_id
  name    = var.dns_hostnames.admin
  type    = "CNAME"
  ttl     = 60
  records = [aws_s3_bucket.admin.bucket_regional_domain_name]
}
