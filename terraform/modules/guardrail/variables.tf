variable "name_prefix" {
  type = string
}

variable "guardrails" {
  description = "Map of guardrail configurations. Key is used as suffix in resource names."
  type = map(object({
    content_filter_strength = optional(string, "LOW")
    description             = optional(string, "")
  }))
  default = {
    standard = {
      content_filter_strength = "LOW"
      description             = "Standard guardrail for general use"
    }
    strict = {
      content_filter_strength = "HIGH"
      description             = "Strict guardrail with high sensitivity"
    }
  }
}
