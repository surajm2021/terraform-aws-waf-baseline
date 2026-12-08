# Custom rules evaluated before the managed groups (priorities 0-3):
#   0 allow-listed IPs skip everything else
#   1 block-listed IPs
#   2 per-IP rate limit
#   3 country block

locals {
  ip_set_scope = var.scope
}

resource "aws_wafv2_ip_set" "allow" {
  count = length(var.ip_allow_cidrs) > 0 ? 1 : 0

  name               = "${var.name}-allow"
  description        = "Trusted source ranges for ${var.name}"
  scope              = local.ip_set_scope
  ip_address_version = "IPV4"
  addresses          = var.ip_allow_cidrs

  tags = var.tags
}

resource "aws_wafv2_ip_set" "block" {
  count = length(var.ip_block_cidrs) > 0 ? 1 : 0

  name               = "${var.name}-block"
  description        = "Blocked source ranges for ${var.name}"
  scope              = local.ip_set_scope
  ip_address_version = "IPV4"
  addresses          = var.ip_block_cidrs

  tags = var.tags
}
