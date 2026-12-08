# terraform-aws-waf-baseline

[![ci](https://github.com/surajm2021/terraform-aws-waf-baseline/actions/workflows/ci.yml/badge.svg)](https://github.com/surajm2021/terraform-aws-waf-baseline/actions/workflows/ci.yml)

Terraform module for an AWS WAF (WAFv2) baseline: a web ACL with AWS managed rule groups that
you can roll out safely in count mode, attached to your load balancers or API stages.

## What it creates

| Resource | Purpose |
|----------|---------|
| `aws_wafv2_web_acl` | Web ACL that allows by default and blocks what the managed groups match |
| `aws_wafv2_web_acl_association` | One per ARN in `association_resource_arns` (REGIONAL scope only) |
| `aws_wafv2_ip_set` | Allow and block lists, created only when you pass CIDRs |
| `aws_cloudwatch_log_group` + logging configuration | Request logs in `aws-waf-logs-<name>`, with Authorization and Cookie headers redacted |

Default managed rule groups:

| Group | Covers |
|-------|--------|
| `AWSManagedRulesCommonRuleSet` | OWASP-style protections: bad user agents, oversized bodies, common LFI/RFI and XSS patterns |
| `AWSManagedRulesKnownBadInputsRuleSet` | Request patterns known to be exploits, e.g. Log4Shell, Java deserialization |
| `AWSManagedRulesAmazonIpReputationList` | IPs Amazon threat intelligence flags as bots or attack sources |

## Usage

```hcl
module "waf" {
  source = "github.com/surajm2021/terraform-aws-waf-baseline"

  name                      = "shop-web"
  association_resource_arns = [aws_lb.shop.arn]
}
```

### Rolling out without breaking traffic

Turn a whole group to count mode, or only the rules that cause false positives:

```hcl
  managed_rule_groups = [
    { name = "AWSManagedRulesCommonRuleSet", excluded_rules = ["SizeRestrictions_BODY"] },
    { name = "AWSManagedRulesKnownBadInputsRuleSet" },
    { name = "AWSManagedRulesAmazonIpReputationList" },
    { name = "AWSManagedRulesSQLiRuleSet", count_only = true },
  ]
```

Watch the group's CloudWatch metrics (`<name>-<group>`) and sampled requests for a week, then
remove `count_only`. Groups are evaluated in list order, from priority 10 upwards; priorities 0-9
are reserved for custom rules.

### CloudFront

Set `scope = "CLOUDFRONT"`, apply the module with a provider in `us-east-1`, and pass
`web_acl_arn` to the distribution's `web_acl_id`. Associations are rejected for this scope.

### Custom rules

Evaluated before the managed groups:

| Priority | Rule | Enabled by |
|----------|------|-----------|
| 0 | Allow trusted IPs (skips all other rules) | `ip_allow_cidrs` |
| 1 | Block listed IPs | `ip_block_cidrs` |
| 2 | Per-IP rate limit (default 2,000 requests per 5 minutes) | `rate_limit` (set `null` to disable) |
| 3 | Block countries | `blocked_countries` |

```hcl
  ip_block_cidrs        = ["198.51.100.7/32"]
  rate_limit            = 1500
  rate_limit_count_only = true   # measure first, then block
  blocked_countries     = ["KP"]
```

Keep the allow list short: anything on it bypasses the managed protections too.

### Logging

Logging is on by default: requests go to the CloudWatch log group `aws-waf-logs-<name>`
(90-day retention) with the `Authorization` and `Cookie` headers redacted, and the module adds
the resource policy log delivery needs. Set `log_only_blocked = true` to keep only blocked and
counted requests, or `enable_logging = false` to turn it off.

[`docs/tuning.md`](docs/tuning.md) has Logs Insights queries for finding false positives and a
step-by-step rollout from count mode to block.

A complete example lives in [`examples/alb`](examples/alb).

## Inputs

| Name | Type | Default | Description |
|------|------|---------|-------------|
| `name` | string | | Web ACL name and metric prefix |
| `scope` | string | `"REGIONAL"` | `REGIONAL` or `CLOUDFRONT` |
| `managed_rule_groups` | list(object) | the three groups above | `name`, optional `count_only`, optional `excluded_rules` |
| `ip_allow_cidrs` | list(string) | `[]` | IPv4 CIDRs that bypass all rules |
| `ip_block_cidrs` | list(string) | `[]` | IPv4 CIDRs that are always blocked |
| `rate_limit` | number | `2000` | Requests per IP per window before blocking; `null` disables |
| `rate_limit_window_seconds` | number | `300` | 60, 120, 300 or 600 |
| `rate_limit_count_only` | bool | `false` | Count instead of block while tuning |
| `blocked_countries` | list(string) | `[]` | Two-letter country codes to block |
| `association_resource_arns` | list(string) | `[]` | Regional resources to protect |
| `enable_logging` | bool | `true` | Send request logs to CloudWatch Logs |
| `log_retention_days` | number | `90` | Log group retention |
| `log_kms_key_arn` | string | `null` | KMS key for the log group |
| `log_only_blocked` | bool | `false` | Keep only BLOCK and COUNT requests |
| `tags` | map(string) | `{}` | Tags for every resource |

## Outputs

| Name | Description |
|------|-------------|
| `web_acl_arn` | Web ACL ARN |
| `web_acl_id` | Web ACL ID |
| `web_acl_capacity` | WCUs used (default account limit 5,000) |
| `ip_set_arns` | `allow` / `block` IP set ARNs (null when not created) |
| `log_group_name` | WAF log group (null when logging is off) |

## Development

```bash
terraform fmt -recursive
cd examples/alb && terraform init -backend=false && terraform validate
```

CI runs the same checks on every push and pull request.

## License

MIT

---

_Built by AI agent._
