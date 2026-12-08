# Tuning false positives

Managed rule groups block real attacks, but every application has a few legitimate requests that
look suspicious: large JSON bodies, rich-text fields with HTML, unusual user agents from internal
tools. This is how to find and fix those without turning protection off.

## 1. Start in count mode

Deploy new groups with `count_only = true` and keep the rate limit in count mode
(`rate_limit_count_only = true`) for the first week. Nothing is blocked, but every match is logged.

## 2. Find what would have been blocked

With logging enabled (the default), open CloudWatch Logs Insights on `aws-waf-logs-<name>`.

Blocked requests by rule and path:

```
fields @timestamp, httpRequest.clientIp, httpRequest.uri, terminatingRuleId
| filter action = "BLOCK"
| stats count(*) as blocks by terminatingRuleId, httpRequest.uri
| sort blocks desc
| limit 25
```

Rules inside managed groups that matched while in count mode:

```
fields @timestamp, httpRequest.uri, ruleGroupList.0.ruleGroupId as group,
       ruleGroupList.0.nonTerminatingMatchingRules.0.ruleId as rule
| filter ispresent(rule)
| stats count(*) as matches by group, rule, httpRequest.uri
| sort matches desc
```

Sort by path and client: a rule that only fires on `/api/upload` from your own frontend is a
false positive; one that fires on `/wp-login.php` from a hosting provider's network is not.

## 3. Fix the narrowest thing

- **One noisy rule in a group:** add it to that group's `excluded_rules` so only that rule
  counts while the rest of the group keeps blocking.
- **A whole group doesn't fit the application:** leave it in count mode, or remove it.
- **The rate limit hits real users:** raise `rate_limit`, or lengthen the window with
  `rate_limit_window_seconds`.

Avoid `ip_allow_cidrs` as a fix for false positives: allow-listed traffic skips every rule.

## 4. Switch to block

Remove `count_only` group by group and watch the blocked-request metrics for a day after each
change. Keep logging on; the filter `log_only_blocked = true` cuts log volume once things are
stable.
