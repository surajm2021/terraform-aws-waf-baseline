# Contributing to terraform-aws-waf-baseline

Thanks for helping improve this module. A WAF sits in front of production traffic, so a careless
change can block real users. This guide explains how to work on the module safely and what a pull
request needs before it is merged.

## Principles

- **New protections are opt-in.** A new rule or group must not start blocking traffic for existing
  users after an upgrade. Default it off, or default it to count mode.
- **Every blocking feature has a count mode.** Anyone adopting a protection should be able to
  measure it before it blocks.
- **Priorities are part of the interface.** Custom rules use priorities 0 to 9 and managed groups
  start at 10. Don't renumber existing rules; it changes evaluation order for everyone.
- **Never log secrets.** New logging options keep the `Authorization` and `Cookie` redaction, and
  any new header that carries credentials should be redacted too.
- **Validate inputs.** Anything that AWS would reject at apply time should fail at plan time with a
  clear message.

## Tooling

- Terraform 1.5 or newer
- Optional: [tflint](https://github.com/terraform-linters/tflint) with the AWS ruleset, and
  [terraform-docs](https://terraform-docs.io/)

## Local checks

```bash
terraform fmt -recursive
cd examples/alb
terraform init -backend=false -input=false
terraform validate
```

These are the checks CI runs. For changes to rule logic, also run `terraform plan` against a
sandbox account and include the relevant part of the plan in the pull request, so reviewers can see
the exact rule JSON.

## Adding a custom rule

1. Add it as a `dynamic "rule"` block in `main.tf`, enabled by a variable (`for_each = ... ? [1] : []`).
2. Use the next free priority between 0 and 9 and document it in the README's custom rules table.
3. Give it a count-mode option if it blocks.
4. Set `visibility_config` with metrics and sampled requests enabled, and a metric name of
   `${var.name}-<rule-name>`.
5. Add the variables with validation, update `examples/alb` if most users will want it, and update
   the README inputs table and `CHANGELOG.md`.

## Adding support for a managed rule group with configuration

Some AWS groups (Bot Control, Account Takeover Prevention) need a `managed_rule_group_configs`
block and cost extra. For these:

- add the configuration as optional attributes, so existing `managed_rule_groups` entries keep
  working unchanged;
- add a short cost note to the README;
- add an example of the smallest useful configuration.

## Commit messages

- Imperative mood, capitalised, no trailing full stop: `Add custom response bodies`.
- Subject under about 72 characters; use the body for the reasoning.
- Call out anything that changes what is blocked by default.

## Pull request checklist

- [ ] `terraform fmt -check -recursive` passes
- [ ] `terraform validate` passes for the example
- [ ] new protections are opt-in or start in count mode
- [ ] new inputs have descriptions, types and validation
- [ ] README (features, inputs, outputs) and CHANGELOG are updated

## Reporting issues

Include your Terraform and AWS provider versions, the module configuration (with ARNs and IPs
removed), and the plan or apply error. For false positives in a managed group, include the rule ID
from the WAF logs; the fix is usually in your configuration rather than in the module.

## License

By contributing you agree that your contributions are licensed under the [MIT License](LICENSE).
