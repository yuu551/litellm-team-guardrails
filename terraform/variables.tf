variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "name_prefix" {
  type    = string
  default = "litellm"
}

variable "litellm_version" {
  type    = string
  default = "main-v1.81.14-stable"
}

variable "litellm_master_key" {
  description = "Master API key for LiteLLM proxy"
  type        = string
  sensitive   = true
}

variable "ecs_cpu" {
  type    = number
  default = 512
}

variable "ecs_memory" {
  type    = number
  default = 1024
}

variable "desired_count" {
  type    = number
  default = 1
}

# Optional features
variable "enable_rds" {
  description = "Enable RDS PostgreSQL for virtual key management"
  type        = bool
  default     = false
}

variable "enable_redis" {
  description = "Enable ElastiCache Redis for caching"
  type        = bool
  default     = false
}

variable "enable_guardrail" {
  description = "Enable Bedrock Guardrails for content filtering"
  type        = bool
  default     = true
}

variable "guardrails" {
  description = "Map of Bedrock Guardrail configurations"
  type = map(object({
    content_filter_strength = optional(string, "MEDIUM")
    description             = optional(string, "")
  }))
  default = {
    standard = {
      content_filter_strength = "MEDIUM"
      description             = "Standard guardrail for general use"
    }
    strict = {
      content_filter_strength = "HIGH"
      description             = "Strict guardrail with high sensitivity"
    }
  }
}

variable "base_guardrail" {
  description = "Default guardrail level for teams without metadata. Set to empty string to disable."
  type        = string
  default     = "standard"
}
