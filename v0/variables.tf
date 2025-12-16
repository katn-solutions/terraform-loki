variable "organization" {
  type        = string
  description = "Organization name for resource naming"
}

variable "cluster_name" {
  type        = string
  description = "Name of the Kubernetes cluster"
}

variable "environment" {
  type        = string
  description = "Environment (dev/staging/prod)"
}

variable "lifecycle_retention_days" {
  type        = number
  description = "S3 lifecycle retention in days for logs bucket"
  default     = 5
}

variable "enable_lifecycle_rules_bucket" {
  type        = bool
  description = "Enable lifecycle policy on rules bucket"
  default     = false
}

variable "enable_lifecycle_admin_bucket" {
  type        = bool
  description = "Enable lifecycle policy on admin bucket"
  default     = false
}

variable "oidc_provider_arn" {
  type        = string
  description = "ARN of the EKS OIDC provider"
}

variable "oidc_provider_url" {
  type        = string
  description = "URL of the EKS OIDC provider (without https://)"
}

variable "service_account_namespace" {
  type        = string
  description = "Kubernetes namespace for Loki service account"
  default     = "logging"
}

variable "service_account_name" {
  type        = string
  description = "Kubernetes service account name for Loki"
  default     = "loki"
}

variable "additional_service_accounts" {
  type = list(object({
    namespace = string
    name      = string
  }))
  description = "Additional service accounts for the IAM role"
  default     = []
}

variable "enable_encryption" {
  type        = bool
  description = "Enable S3 bucket encryption"
  default     = true
}

variable "tags" {
  type        = map(string)
  description = "Additional tags for resources"
  default     = {}
}

variable "enable_dns" {
  type        = bool
  description = "Enable DNS record creation"
  default     = false
}

variable "dns_hostnames" {
  type = object({
    logs  = string
    rules = string
    admin = string
  })
  description = "DNS hostnames for Loki buckets (required if enable_dns=true)"
  default = {
    logs  = ""
    rules = ""
    admin = ""
  }
}

variable "dns_provider" {
  type        = string
  description = "DNS provider to use (cloudflare or route53)"
  default     = "cloudflare"
  validation {
    condition     = contains(["cloudflare", "route53"], var.dns_provider)
    error_message = "dns_provider must be either 'cloudflare' or 'route53'"
  }
}

variable "dns_zone_id" {
  type        = string
  description = "DNS Zone ID (Cloudflare Zone ID or Route53 Hosted Zone ID)"
  default     = ""
}
