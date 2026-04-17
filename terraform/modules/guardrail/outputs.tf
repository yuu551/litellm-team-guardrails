output "guardrails" {
  description = "Map of guardrail name to {id, version}"
  value = {
    for k, _ in var.guardrails : k => {
      id      = aws_bedrock_guardrail.this[k].guardrail_id
      version = tostring(aws_bedrock_guardrail_version.this[k].version)
    }
  }
}
