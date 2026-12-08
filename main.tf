locals {
  # Managed groups start at priority 10, leaving 0-9 free for custom rules.
  managed_rule_groups = [
    for index, group in var.managed_rule_groups : merge(group, { priority = 10 + index })
  ]
}

resource "aws_wafv2_web_acl" "this" {
  name        = var.name
  description = "Baseline web ACL (terraform-aws-waf-baseline)"
  scope       = var.scope

  default_action {
    allow {}
  }

  dynamic "rule" {
    for_each = local.managed_rule_groups

    content {
      name     = rule.value.name
      priority = rule.value.priority

      override_action {
        dynamic "none" {
          for_each = rule.value.count_only ? [] : [1]
          content {}
        }

        dynamic "count" {
          for_each = rule.value.count_only ? [1] : []
          content {}
        }
      }

      statement {
        managed_rule_group_statement {
          name        = rule.value.name
          vendor_name = "AWS"

          dynamic "rule_action_override" {
            for_each = rule.value.excluded_rules

            content {
              name = rule_action_override.value

              action_to_use {
                count {}
              }
            }
          }
        }
      }

      visibility_config {
        cloudwatch_metrics_enabled = true
        metric_name                = "${var.name}-${rule.value.name}"
        sampled_requests_enabled   = true
      }
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = var.name
    sampled_requests_enabled   = true
  }

  tags = var.tags
}

resource "aws_wafv2_web_acl_association" "this" {
  count = length(var.association_resource_arns)

  resource_arn = var.association_resource_arns[count.index]
  web_acl_arn  = aws_wafv2_web_acl.this.arn

  lifecycle {
    precondition {
      condition     = var.scope == "REGIONAL"
      error_message = "Associations only apply to REGIONAL web ACLs. Attach a CLOUDFRONT web ACL with the distribution's web_acl_id instead."
    }
  }
}
