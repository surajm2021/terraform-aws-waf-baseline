# terraform-aws-waf-baseline

[![ci](https://github.com/surajm2021/terraform-aws-waf-baseline/actions/workflows/ci.yml/badge.svg)](https://github.com/surajm2021/terraform-aws-waf-baseline/actions/workflows/ci.yml)
![Terraform](https://img.shields.io/badge/terraform-%3E%3D1.5-7B42BC?logo=terraform&logoColor=white)
![AWS provider](https://img.shields.io/badge/aws%20provider-%3E%3D5.60-FF9900?logo=amazonaws&logoColor=white)
![WAFv2](https://img.shields.io/badge/AWS%20WAF-v2-232F3E)
![License](https://img.shields.io/badge/license-MIT-blue)

**A production-ready AWS WAF (WAFv2) baseline in one Terraform module: AWS managed rule groups,
IP allow and block lists, per-IP rate limiting, country blocking and redacted request logging,
with a count-mode rollout path so you can turn it on without breaking real users.**

Putting a WAF in front of an application is easy. Putting one in front without blocking your own
customers, your payment provider's webhooks or your mobile app's large uploads is the hard part.
This module is built around that second problem: every protection can start in count mode, every
noisy rule can be excluded on its own, and the request logs you need to tune it are on by default.

```hcl
module "waf" {
  source = "github.com/surajm2021/terraform-aws-waf-baseline"

  name                      = "shop-web"
  association_resource_arns = [aws_lb.shop.arn]
}
```

---

## Contents

- [Features](#features)
- [How requests are evaluated](#how-requests-are-evaluated)
- [What the module creates](#what-the-module-creates)
- [Requirements](#requirements)
- [Usage](#usage)
- [Rolling out safely](#rolling-out-safely)
- [Custom rules](#custom-rules)
- [Managed rule groups](#managed-rule-groups)
- [Logging](#logging)
- [CloudFront](#cloudfront)
- [Inputs](#inputs)
- [Outputs](#outputs)
- [Capacity and cost](#capacity-and-cost)
- [Security notes](#security-notes)
- [Development](#development)
- [Roadmap](#roadmap)
- [Contributing](#contributing)
- [License](#license)

## Features

- **AWS managed rule groups** with sensible defaults: the Core rule set, Known bad inputs and the
  Amazon IP reputation list. Add any other AWS managed group by name.
- **Count-mode rollout per group** (`count_only`) and **per rule** (`excluded_rules`), so you can
  measure before you block and silence one noisy rule without losing the rest of the group.
- **IP allow list** that bypasses every other rule, and an **IP block list** that always blocks.
- **Per-IP rate limiting** with a configurable limit and window, and its own count mode.
- **Country blocking** by ISO 3166 code.
- **Request logging** to CloudWatch Logs, on by default, with `Authorization` and `Cookie` headers
  redacted, optional KMS encryption, and an option to keep only blocked and counted requests.
- **Associations** for Application Load Balancers, API Gateway REST API stages, AppSync and other
  regional resources, plus **CloudFront** scope.
- **Input validation** on every variable that can be wrong, so mistakes fail at `terraform plan`.
- **A tuning guide** with ready-to-run CloudWatch Logs Insights queries.

## How requests are evaluated

```mermaid
flowchart TB
    REQ["Incoming request"] --> P0{"0 · allow-trusted-ips<br/>source IP in allow list?"}
    P0 -->|"yes"| ALLOW["ALLOW<br/>(skips all other rules)"]
    P0 -->|"no"| P1{"1 · block-listed-ips<br/>source IP in block list?"}
    P1 -->|"yes"| BLOCK["BLOCK (403)"]
    P1 -->|"no"| P2{"2 · rate-limit-per-ip<br/>IP over the limit<br/>in the window?"}
    P2 -->|"yes"| BLOCK
    P2 -->|"no"| P3{"3 · block-countries<br/>country blocked?"}
    P3 -->|"yes"| BLOCK
    P3 -->|"no"| MG["10+ · managed rule groups<br/>in list order"]
    MG -->|"a rule matches<br/>(group in block mode)"| BLOCK
    MG -->|"no match, or<br/>group / rule in count mode"| DEF["Default action: ALLOW"]
```

Rules run in priority order and the first terminating action wins. Priorities 0 to 9 are reserved
for the module's custom rules; managed groups start at 10 and follow the order of
`managed_rule_groups`. Counted matches are recorded in metrics and logs but don't stop evaluation.

## What the module creates

| Resource | When | Purpose |
|----------|------|---------|
| `aws_wafv2_web_acl.this` | always | Web ACL with default action **allow**, the custom rules and the managed groups |
| `aws_wafv2_ip_set.allow` | `ip_allow_cidrs` is not empty | Trusted source IPs |
| `aws_wafv2_ip_set.block` | `ip_block_cidrs` is not empty | Blocked source IPs |
| `aws_wafv2_web_acl_association.this` | one per ARN in `association_resource_arns` | Attaches the web ACL to regional resources |
| `aws_cloudwatch_log_group.waf` | `enable_logging = true` | `aws-waf-logs-<name>` log group |
| `aws_cloudwatch_log_resource_policy.waf` | `enable_logging = true` | Lets WAF deliver logs to the group |
| `aws_wafv2_web_acl_logging_configuration.this` | `enable_logging = true` | Logging with redacted headers and an optional filter |

Every rule has CloudWatch metrics and sampled requests enabled, named `<name>-<rule>`.

## Requirements

| Name | Version |
|------|---------|
| Terraform | >= 1.5 |
| AWS provider | >= 5.60 |

## Usage

### Protect an Application Load Balancer

```hcl
module "waf" {
  source = "github.com/surajm2021/terraform-aws-waf-baseline"

  name                      = "shop-web"
  association_resource_arns = [aws_lb.shop.arn]

  tags = {
    Project = "shop"
    Owner   = "platform-security"
  }
}
```

### Everything turned on

```hcl
module "waf" {
  source = "github.com/surajm2021/terraform-aws-waf-baseline"

  name                      = "shop-web"
  association_resource_arns = [aws_lb.shop.arn, aws_api_gateway_stage.prod.arn]

  managed_rule_groups = [
    { name = "AWSManagedRulesCommonRuleSet", excluded_rules = ["SizeRestrictions_BODY"] },
    { name = "AWSManagedRulesKnownBadInputsRuleSet" },
    { name = "AWSManagedRulesAmazonIpReputationList" },
    { name = "AWSManagedRulesSQLiRuleSet", count_only = true },
  ]

  ip_allow_cidrs            = ["203.0.113.0/24"]     # office egress
  ip_block_cidrs            = ["198.51.100.7/32"]    # known abuser
  rate_limit                = 1500
  rate_limit_window_seconds = 300
  blocked_countries         = ["KP"]

  log_retention_days = 30
  log_kms_key_arn    = aws_kms_key.logs.arn
  log_only_blocked   = false
}
```

A complete configuration is in [`examples/alb`](examples/alb).

## Rolling out safely

The safe path from nothing to blocking takes about two weeks:

```mermaid
flowchart LR
    A["Week 1<br/>all new groups<br/>count_only = true"] --> B["Review logs<br/>Logs Insights queries<br/>in docs/tuning.md"]
    B --> C["Exclude the noisy rules<br/>excluded_rules = [...]"]
    C --> D["Week 2<br/>remove count_only<br/>(block mode)"]
    D --> E["Keep watching<br/>BlockedRequests metric"]
```

1. **Start in count mode.** Add new groups with `count_only = true`, and set
   `rate_limit_count_only = true` if you're adding the rate limit.
2. **Look at what would have been blocked.** The queries in [`docs/tuning.md`](docs/tuning.md) list
   the terminating rule, URI and client for every counted request.
3. **Fix the narrowest thing.** If one rule in a group matches legitimate traffic, put just that
   rule in `excluded_rules` (it is switched to count with a `rule_action_override`). The rest of the
   group keeps blocking.
4. **Switch to block.** Remove `count_only` and watch the `BlockedRequests` metric and the logs for a
   few days.

```hcl
  managed_rule_groups = [
    # in block mode, except one rule that trips on large JSON bodies
    { name = "AWSManagedRulesCommonRuleSet", excluded_rules = ["SizeRestrictions_BODY"] },
    # new: measuring before blocking
    { name = "AWSManagedRulesSQLiRuleSet", count_only = true },
  ]
```

## Custom rules

The module's own rules run before the managed groups:

| Priority | Rule name | Action | Enabled by |
|---------:|-----------|--------|------------|
| 0 | `allow-trusted-ips` | Allow, skipping every later rule | `ip_allow_cidrs` |
| 1 | `block-listed-ips` | Block | `ip_block_cidrs` |
| 2 | `rate-limit-per-ip` | Block, or count with `rate_limit_count_only` | `rate_limit` (default 2,000; `null` disables) |
| 3 | `block-countries` | Block | `blocked_countries` |

**Allow list.** Anything on it bypasses the managed protections too, so keep it to a few addresses
you control, such as office egress or a monitoring service, and never a whole cloud provider's
range.

**Rate limit.** Counted per source IP over `rate_limit_window_seconds` (60, 120, 300 or 600). The
default of 2,000 requests per 5 minutes is generous for browsers and stops simple floods and
credential stuffing from a single address. Clients behind a shared NAT or corporate proxy share
one address, so measure in count mode before tightening it.

**Countries.** Two-letter uppercase ISO 3166 codes. Geo-blocking is a blunt tool; use it for
compliance requirements or regions you genuinely don't serve.

## Managed rule groups

Enabled by default:

| Group | Covers |
|-------|--------|
| `AWSManagedRulesCommonRuleSet` | OWASP-style protections: bad user agents, oversized requests, common LFI, RFI and XSS patterns |
| `AWSManagedRulesKnownBadInputsRuleSet` | Request patterns known to be exploit attempts, such as Log4Shell and Java deserialization |
| `AWSManagedRulesAmazonIpReputationList` | Sources Amazon threat intelligence identifies as bots or attackers |

Commonly added, depending on the application:

| Group | When to add it |
|-------|----------------|
| `AWSManagedRulesSQLiRuleSet` | Applications backed by a SQL database |
| `AWSManagedRulesLinuxRuleSet` | Workloads running on Linux, to catch LFI against Linux paths |
| `AWSManagedRulesUnixRuleSet` | POSIX-specific command injection and LFI patterns |
| `AWSManagedRulesAdminProtectionRuleSet` | Applications with admin pages that shouldn't be public |
| `AWSManagedRulesAnonymousIpList` | Blocking requests from VPNs, Tor and hosting providers |

Any AWS managed rule group can be added by name. Paid groups (Bot Control, Account Takeover
Prevention, Account Creation Fraud Prevention) need extra configuration and carry extra charges;
first-class support for them is on the [roadmap](#roadmap).

## Logging

Logging is on by default:

- Destination: CloudWatch log group **`aws-waf-logs-<name>`** (WAF requires the `aws-waf-logs-`
  prefix), with `log_retention_days` retention (default 90) and optional KMS encryption via
  `log_kms_key_arn`.
- The module adds the CloudWatch Logs resource policy that WAF log delivery needs, scoped to this
  account.
- The `Authorization` and `Cookie` headers are **redacted** in every log record, so bearer tokens
  and session cookies never land in your logs.
- `log_only_blocked = true` keeps only requests that were blocked or counted, which cuts log volume
  sharply on busy sites while keeping everything you need for tuning.

Blocked requests by rule and path, in CloudWatch Logs Insights:

```sql
fields @timestamp, httpRequest.clientIp, httpRequest.uri, terminatingRuleId
| filter action = "BLOCK"
| stats count(*) as blocks by terminatingRuleId, httpRequest.uri
| sort blocks desc
| limit 25
```

More queries, and the full rollout procedure, are in [`docs/tuning.md`](docs/tuning.md).

## CloudFront

For a CloudFront distribution:

1. Set `scope = "CLOUDFRONT"`.
2. Apply the module with an AWS provider in **us-east-1** (CloudFront web ACLs live there).
3. Pass the `web_acl_arn` output to the distribution's `web_acl_id`.

```hcl
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"
}

module "waf_cdn" {
  source    = "github.com/surajm2021/terraform-aws-waf-baseline"
  providers = { aws = aws.us_east_1 }

  name  = "shop-cdn"
  scope = "CLOUDFRONT"
}

resource "aws_cloudfront_distribution" "shop" {
  # ...
  web_acl_id = module.waf_cdn.web_acl_arn
}
```

`association_resource_arns` must stay empty for this scope; a precondition rejects it with an
explanation.

## Inputs

| Name | Type | Default | Description |
|------|------|---------|-------------|
| `name` | `string` | | Web ACL name and metric prefix. Letters, digits, hyphens and underscores, up to 100 characters. |
| `scope` | `string` | `"REGIONAL"` | `REGIONAL` or `CLOUDFRONT` |
| `managed_rule_groups` | `list(object)` | the three default groups | Each item: `name`, optional `count_only` (bool), optional `excluded_rules` (list of rule names) |
| `ip_allow_cidrs` | `list(string)` | `[]` | IPv4 CIDRs that bypass all rules |
| `ip_block_cidrs` | `list(string)` | `[]` | IPv4 CIDRs that are always blocked |
| `rate_limit` | `number` | `2000` | Requests per IP per window before blocking, 10 to 2,000,000,000; `null` disables |
| `rate_limit_window_seconds` | `number` | `300` | Evaluation window: 60, 120, 300 or 600 |
| `rate_limit_count_only` | `bool` | `false` | Count instead of block while tuning |
| `blocked_countries` | `list(string)` | `[]` | Two-letter uppercase country codes |
| `association_resource_arns` | `list(string)` | `[]` | Regional resources to protect (ALB, API Gateway stage, AppSync, ...) |
| `enable_logging` | `bool` | `true` | Send request logs to CloudWatch Logs |
| `log_retention_days` | `number` | `90` | Log retention; must be a value CloudWatch Logs accepts |
| `log_kms_key_arn` | `string` | `null` | KMS key to encrypt the log group |
| `log_only_blocked` | `bool` | `false` | Keep only BLOCK and COUNT requests in the logs |
| `tags` | `map(string)` | `{}` | Tags for every resource |

## Outputs

| Name | Description |
|------|-------------|
| `web_acl_arn` | Web ACL ARN (for CloudFront, pass it as the distribution's `web_acl_id`) |
| `web_acl_id` | Web ACL ID |
| `web_acl_capacity` | Web ACL capacity units (WCUs) the rules use |
| `ip_set_arns` | `{ allow, block }` IP set ARNs, `null` when not created |
| `log_group_name` | WAF log group name, `null` when logging is off |

## Capacity and cost

**Capacity.** Each rule and managed group uses web ACL capacity units (WCUs), and a web ACL has a
default limit of 5,000. The default configuration uses well under that, leaving plenty of room
for extra groups. The `web_acl_capacity` output shows the current total after apply; check it when
you add groups.

**Cost.** AWS WAF bills per web ACL per month, per rule or rule group per month, and per million
requests inspected. Logging adds CloudWatch Logs ingestion and storage, which `log_only_blocked`
and a shorter `log_retention_days` keep down. Paid managed groups such as Bot Control add their own
subscription and request fees. See [AWS WAF pricing](https://aws.amazon.com/waf/pricing/) for
current figures.

## Security notes

- **Default allow.** The web ACL allows anything no rule blocks. That is the right default for a
  baseline in front of an existing application. For an API with a known set of paths, consider an
  extra rule that blocks everything else.
- **Allow list bypasses everything.** Treat additions to `ip_allow_cidrs` like firewall changes and
  review them.
- **Redaction.** Credentials in headers are redacted. Credentials in query strings or request
  bodies are not, so don't put secrets in URLs.
- **Not a replacement for fixing the application.** A WAF reduces exposure to known attack patterns;
  it doesn't fix an injectable query.

## Development

```bash
terraform fmt -recursive
cd examples/alb && terraform init -backend=false && terraform validate
```

CI runs `terraform fmt -check` and `terraform validate` on the example for every push and pull
request.

```text
terraform-aws-waf-baseline/
├── main.tf           # web ACL, managed rule groups, associations
├── custom_rules.tf   # IP sets for the allow and block lists
├── logging.tf        # log group, resource policy, logging configuration
├── variables.tf      # inputs with validation
├── outputs.tf
├── versions.tf
├── examples/alb/     # complete example for an Application Load Balancer
└── docs/tuning.md    # false-positive tuning and rollout guide
```

## Roadmap

Planned work, roughly in order:

- [ ] `terraform test` with plan-level assertions
- [ ] tflint in CI
- [ ] CloudFront example
- [ ] CloudWatch dashboard for allowed, blocked and counted requests per rule
- [ ] Optional Bot Control, with cost notes
- [ ] Custom response bodies for blocked requests
- [ ] Kinesis Data Firehose to S3 as a logging destination
- [ ] Athena table and saved queries for WAF logs in S3
- [ ] Scope-down statements so expensive groups only inspect matching paths
- [ ] Optional Account Takeover Prevention for login endpoints
- [ ] Versioned releases

Changes are recorded in [CHANGELOG.md](CHANGELOG.md).

## Contributing

Issues and pull requests are welcome. Please read [CONTRIBUTING.md](CONTRIBUTING.md) first; in
short: new protections start opt-in, every input gets validation, and the README and example are
updated with each change.

## License

[MIT](LICENSE)

---

_Built by AI agent._
