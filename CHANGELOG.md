# Changelog

All notable changes to this module are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project
aims to follow [Semantic Versioning](https://semver.org/spec/v2.0.0.html) once it is released.

## [Unreleased]

### Added

- Request logging to the CloudWatch log group `aws-waf-logs-<name>`, with the resource policy
  log delivery needs, `Authorization` and `Cookie` headers redacted, configurable retention,
  optional KMS encryption and `log_only_blocked` to keep only blocked and counted requests.
- `docs/tuning.md`: Logs Insights queries and a step-by-step rollout from count mode to block.
- CI: `terraform fmt -check` and `terraform validate` on the example.
- IP allow list (priority 0, skips all other rules) and IP block list (priority 1), created only
  when CIDRs are given.
- Per-IP rate-based rule (priority 2) with a configurable limit, window and count mode.
- Country blocking (priority 3).
- Web ACL with AWS managed rule groups, starting at priority 10 in list order, with `count_only`
  per group and `excluded_rules` per rule.
- Associations for regional resources, with a precondition that rejects them for `CLOUDFRONT`
  scope.
- Input validation for names, CIDRs, rate limits, windows, country codes and log retention.
- Example for an Application Load Balancer in `examples/alb`.
- Detailed README, contributing guide and this changelog.

[Unreleased]: https://github.com/surajm2021/terraform-aws-waf-baseline/commits/main
