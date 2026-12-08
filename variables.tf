variable "name" {
  description = "Name of the web ACL; also used as the CloudWatch metric prefix."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9_-]{1,100}$", var.name))
    error_message = "name may contain letters, digits, hyphens and underscores (max 100)."
  }
}

variable "scope" {
  description = "REGIONAL for ALB, API Gateway, AppSync and Cognito; CLOUDFRONT for CloudFront (must be deployed in us-east-1)."
  type        = string
  default     = "REGIONAL"

  validation {
    condition     = contains(["REGIONAL", "CLOUDFRONT"], var.scope)
    error_message = "scope must be REGIONAL or CLOUDFRONT."
  }
}

variable "managed_rule_groups" {
  description = <<-EOT
    AWS managed rule groups, evaluated in list order. Set count_only = true to roll a group out in
    count mode first, and list noisy rules in excluded_rules to switch just those to count.
  EOT
  type = list(object({
    name           = string
    count_only     = optional(bool, false)
    excluded_rules = optional(list(string), [])
  }))
  default = [
    { name = "AWSManagedRulesCommonRuleSet" },
    { name = "AWSManagedRulesKnownBadInputsRuleSet" },
    { name = "AWSManagedRulesAmazonIpReputationList" },
  ]
}

variable "ip_allow_cidrs" {
  description = "IPv4 CIDRs that bypass every other rule (office ranges, uptime monitors). Use sparingly."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for c in var.ip_allow_cidrs : can(regex("^[0-9.]+/[0-9]+$", c)) && can(cidrhost(c, 0))])
    error_message = "ip_allow_cidrs must be IPv4 CIDRs such as 203.0.113.0/24."
  }
}

variable "ip_block_cidrs" {
  description = "IPv4 CIDRs that are always blocked."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for c in var.ip_block_cidrs : can(regex("^[0-9.]+/[0-9]+$", c)) && can(cidrhost(c, 0))])
    error_message = "ip_block_cidrs must be IPv4 CIDRs such as 198.51.100.7/32."
  }
}

variable "rate_limit" {
  description = "Maximum requests per client IP within the evaluation window before it is blocked. null disables the rule."
  type        = number
  default     = 2000

  validation {
    condition     = var.rate_limit == null || try(var.rate_limit >= 10 && var.rate_limit <= 2000000000, false)
    error_message = "rate_limit must be between 10 and 2,000,000,000, or null."
  }
}

variable "rate_limit_window_seconds" {
  description = "Window the rate limit counts over: 60, 120, 300 or 600 seconds."
  type        = number
  default     = 300

  validation {
    condition     = contains([60, 120, 300, 600], var.rate_limit_window_seconds)
    error_message = "rate_limit_window_seconds must be 60, 120, 300 or 600."
  }
}

variable "rate_limit_count_only" {
  description = "Count instead of block when an IP exceeds the rate limit, to tune the threshold first."
  type        = bool
  default     = false
}

variable "blocked_countries" {
  description = "ISO 3166-1 alpha-2 country codes to block, e.g. [\"KP\"]. Empty disables the rule."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for c in var.blocked_countries : can(regex("^[A-Z]{2}$", c))])
    error_message = "blocked_countries must be two-letter uppercase country codes."
  }
}

variable "association_resource_arns" {
  description = "ARNs of regional resources (ALB, API Gateway stage, ...) to protect. Not used with CLOUDFRONT scope."
  type        = list(string)
  default     = []
}

variable "enable_logging" {
  description = "Send WAF request logs to a CloudWatch log group named aws-waf-logs-<name>."
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "Retention for the WAF log group."
  type        = number
  default     = 90

  validation {
    condition = contains(
      [1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1096, 1827, 2192, 2557, 2922, 3288, 3653],
      var.log_retention_days
    )
    error_message = "log_retention_days must be a value CloudWatch Logs accepts (1, 3, 5, 7, 14, 30, 60, 90, 120, ... 3653)."
  }
}

variable "log_kms_key_arn" {
  description = "Optional KMS key to encrypt the log group. Its key policy must allow the CloudWatch Logs service."
  type        = string
  default     = null
}

variable "log_only_blocked" {
  description = "Keep only BLOCK and COUNT requests in the logs to cut volume."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags added to every resource the module creates."
  type        = map(string)
  default     = {}
}
