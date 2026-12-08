output "web_acl_arn" {
  description = "ARN of the web ACL. For CloudFront, pass it as the distribution's web_acl_id."
  value       = aws_wafv2_web_acl.this.arn
}

output "web_acl_id" {
  description = "ID of the web ACL."
  value       = aws_wafv2_web_acl.this.id
}

output "web_acl_capacity" {
  description = "Web ACL capacity units (WCUs) the rules use; the default limit is 5,000."
  value       = aws_wafv2_web_acl.this.capacity
}

output "ip_set_arns" {
  description = "ARNs of the allow and block IP sets (null when not created)."
  value = {
    allow = one(aws_wafv2_ip_set.allow[*].arn)
    block = one(aws_wafv2_ip_set.block[*].arn)
  }
}

output "log_group_name" {
  description = "CloudWatch log group receiving WAF logs (null when logging is off)."
  value       = one(aws_cloudwatch_log_group.waf[*].name)
}
