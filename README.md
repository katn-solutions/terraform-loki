# terraform-loki

Terraform module for provisioning AWS infrastructure to support Loki log aggregation system.

## Overview

This module creates the necessary AWS resources for Loki to store logs in S3:

- 3 S3 buckets (logs, rules, admin) with lifecycle policies
- S3 encryption and public access blocking
- IAM roles with IRSA (IAM Roles for Service Accounts) for Kubernetes pod authentication
- Optional DNS records (Cloudflare or Route53)

## Requirements

| Name | Version |
|------|---------|
| terraform | >= 1.1.7, < 2.0.0 |
| aws | >= 5.39.0, < 6.0.0 |
| cloudflare | 4.8.0 |

## Providers

| Name | Version |
|------|---------|
| aws | >= 5.39.0, < 6.0.0 |
| cloudflare | 4.8.0 |

## Usage

### Basic Setup

```hcl
module "loki" {
  source = "git::https://github.com/katn-solutions/terraform-loki.git//v0?ref=v1.0.0"

  organization = "myorg"
  cluster_name = "prod-cluster"
  environment  = "prod"

  oidc_provider_arn = "arn:aws:iam::123456789012:oidc-provider/oidc.eks.us-west-2.amazonaws.com/id/EXAMPLE"
  oidc_provider_url = "oidc.eks.us-west-2.amazonaws.com/id/EXAMPLE"

  service_account_namespace = "logging"
  service_account_name      = "loki"

  lifecycle_retention_days = 7

  tags = {
    Team = "platform"
  }
}
```

### With Optional Lifecycle Policies on All Buckets

```hcl
module "loki" {
  source = "git::https://github.com/katn-solutions/terraform-loki.git//v0?ref=v1.0.0"

  organization = "myorg"
  cluster_name = "prod-cluster"
  environment  = "prod"

  oidc_provider_arn = "arn:aws:iam::123456789012:oidc-provider/oidc.eks.us-west-2.amazonaws.com/id/EXAMPLE"
  oidc_provider_url = "oidc.eks.us-west-2.amazonaws.com/id/EXAMPLE"

  lifecycle_retention_days         = 5
  enable_lifecycle_rules_bucket    = true
  enable_lifecycle_admin_bucket    = true
}
```

### With DNS

```hcl
module "loki" {
  source = "git::https://github.com/katn-solutions/terraform-loki.git//v0?ref=v1.0.0"

  organization = "myorg"
  cluster_name = "prod-cluster"
  environment  = "prod"

  oidc_provider_arn = "arn:aws:iam::123456789012:oidc-provider/oidc.eks.us-west-2.amazonaws.com/id/EXAMPLE"
  oidc_provider_url = "oidc.eks.us-west-2.amazonaws.com/id/EXAMPLE"

  # DNS configuration
  enable_dns    = true
  dns_provider  = "cloudflare"
  dns_zone_id   = "your-zone-id"
  dns_hostnames = {
    logs  = "loki-logs.example.com"
    rules = "loki-rules.example.com"
    admin = "loki-admin.example.com"
  }
}
```

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| organization | Organization name for resource naming | `string` | n/a | yes |
| cluster_name | Name of the Kubernetes cluster | `string` | n/a | yes |
| environment | Environment (dev/staging/prod) | `string` | n/a | yes |
| oidc_provider_arn | ARN of the EKS OIDC provider | `string` | n/a | yes |
| oidc_provider_url | URL of the EKS OIDC provider (without https://) | `string` | n/a | yes |
| service_account_namespace | Kubernetes namespace for Loki service account | `string` | `"logging"` | no |
| service_account_name | Kubernetes service account name for Loki | `string` | `"loki"` | no |
| additional_service_accounts | Additional service accounts for the IAM role | `list(object)` | `[]` | no |
| lifecycle_retention_days | S3 lifecycle retention in days for logs bucket | `number` | `5` | no |
| enable_lifecycle_rules_bucket | Enable lifecycle policy on rules bucket | `bool` | `false` | no |
| enable_lifecycle_admin_bucket | Enable lifecycle policy on admin bucket | `bool` | `false` | no |
| enable_encryption | Enable S3 bucket encryption | `bool` | `true` | no |
| tags | Additional tags for resources | `map(string)` | `{}` | no |
| enable_dns | Enable DNS record creation | `bool` | `false` | no |
| dns_hostnames | DNS hostnames for Loki buckets | `object` | `{logs="", rules="", admin=""}` | no |
| dns_provider | DNS provider to use (cloudflare or route53) | `string` | `"cloudflare"` | no |
| dns_zone_id | DNS Zone ID | `string` | `""` | no |

## Outputs

| Name | Description |
|------|-------------|
| logs_bucket_name | Name of the Loki logs S3 bucket |
| logs_bucket_arn | ARN of the Loki logs S3 bucket |
| rules_bucket_name | Name of the Loki rules S3 bucket |
| rules_bucket_arn | ARN of the Loki rules S3 bucket |
| admin_bucket_name | Name of the Loki admin S3 bucket |
| admin_bucket_arn | ARN of the Loki admin S3 bucket |
| iam_role_arn | ARN of the Loki IAM role for IRSA |
| iam_role_name | Name of the Loki IAM role |
| dns_hostnames | DNS hostnames for Loki buckets (if enabled) |

## Kubernetes Integration

After creating the infrastructure, annotate your Kubernetes ServiceAccount with the IAM role ARN:

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: loki
  namespace: logging
  annotations:
    eks.amazonaws.com/role-arn: arn:aws:iam::123456789012:role/myorg-loki-prod-cluster-prod
```

Configure Loki to use the S3 buckets:

```yaml
storage:
  s3:
    bucketnames: myorg-loki-logs-prod-cluster-prod
    insecure: false
    region: us-west-2
    s3forcepathstyle: false

ruler:
  storage:
    type: s3
    s3:
      bucketnames: myorg-loki-rules-prod-cluster-prod
```

## Security

This module implements security best practices:

- **S3 encryption at rest** using AES256
- **Public access blocking** on all S3 buckets
- **IAM least privilege** with bucket-scoped policies
- **IRSA authentication** eliminates need for long-lived credentials
- **Lifecycle policies** for automatic data retention management

## Three-Bucket Architecture

Loki uses three separate S3 buckets for different purposes:

- **Logs bucket**: Primary log storage with lifecycle policy (default: 5 days)
- **Rules bucket**: Alerting and recording rules (no lifecycle by default)
- **Admin bucket**: Administrative data (no lifecycle by default)

This separation allows for different retention policies and access controls per bucket type.

## Testing

```bash
# Lint and validate
make lint

# Run unit tests
make test-unit

# Run compliance tests
make test-compliance

# Run all tests
make all
```

## License

Copyright © 2025 KATN Solutions. All rights reserved.
