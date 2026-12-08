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

variable "association_resource_arns" {
  description = "ARNs of regional resources (ALB, API Gateway stage, ...) to protect. Not used with CLOUDFRONT scope."
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Tags added to every resource the module creates."
  type        = map(string)
  default     = {}
}
