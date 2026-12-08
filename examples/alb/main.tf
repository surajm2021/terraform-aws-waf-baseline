terraform {
  required_version = ">= 1.5"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = "eu-west-1"
}

variable "alb_arn" {
  description = "ARN of the Application Load Balancer to protect."
  type        = string
  default     = "arn:aws:elasticloadbalancing:eu-west-1:123456789012:loadbalancer/app/shop/0123456789abcdef"
}

module "waf" {
  source = "../.."

  name                      = "shop-web"
  association_resource_arns = [var.alb_arn]

  managed_rule_groups = [
    { name = "AWSManagedRulesCommonRuleSet", excluded_rules = ["SizeRestrictions_BODY"] },
    { name = "AWSManagedRulesKnownBadInputsRuleSet" },
    { name = "AWSManagedRulesAmazonIpReputationList" },
    { name = "AWSManagedRulesSQLiRuleSet", count_only = true },
  ]

  tags = {
    Project = "shop"
  }
}

output "web_acl_arn" {
  value = module.waf.web_acl_arn
}
