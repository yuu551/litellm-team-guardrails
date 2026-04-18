# =============================================================================
# Bedrock Guardrails (multiple, created via for_each)
# =============================================================================
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

resource "aws_bedrock_guardrail" "this" {
  for_each = var.guardrails

  name                      = "${var.name_prefix}-guardrail-${each.key}"
  description               = each.value.description != "" ? each.value.description : "Guardrail: ${each.key}"
  blocked_input_messaging   = "リクエストがガードレールによりブロックされました。"
  blocked_outputs_messaging = "レスポンスがガードレールによりブロックされました。"

  cross_region_config {
    guardrail_profile_identifier = "arn:aws:bedrock:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}:guardrail-profile/us.guardrail.v1:0"
  }

  content_policy_config {
    filters_config {
      type            = "HATE"
      input_strength  = each.value.content_filter_strength
      output_strength = each.value.content_filter_strength
    }
    filters_config {
      type            = "INSULTS"
      input_strength  = each.value.content_filter_strength
      output_strength = each.value.content_filter_strength
    }
    filters_config {
      type            = "SEXUAL"
      input_strength  = each.value.content_filter_strength
      output_strength = each.value.content_filter_strength
    }
    filters_config {
      type            = "VIOLENCE"
      input_strength  = each.value.content_filter_strength
      output_strength = each.value.content_filter_strength
    }
    filters_config {
      type            = "MISCONDUCT"
      input_strength  = each.value.content_filter_strength
      output_strength = each.value.content_filter_strength
    }
    filters_config {
      type            = "PROMPT_ATTACK"
      input_strength  = each.value.content_filter_strength
      output_strength = "NONE"
    }

    tier_config {
      tier_name = "STANDARD"
    }
  }

  tags = { Name = "${var.name_prefix}-guardrail-${each.key}" }
}

# =============================================================================
# Guardrail Versions
# =============================================================================
resource "aws_bedrock_guardrail_version" "this" {
  for_each = var.guardrails

  guardrail_arn = aws_bedrock_guardrail.this[each.key].guardrail_arn
  description   = "Managed by Terraform"
}
