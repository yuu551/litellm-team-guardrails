variable "name_prefix" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "public_subnet_ids" {
  type = list(string)
}

variable "private_subnet_ids" {
  type = list(string)
}

variable "litellm_version" {
  type = string
}

variable "litellm_master_key" {
  type      = string
  sensitive = true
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

variable "litellm_config" {
  description = "LiteLLM config.yaml content"
  type        = string
}

# Optional: RDS
variable "database_url" {
  type      = string
  default   = ""
  sensitive = true
}

# Optional: Redis
variable "redis_host" {
  type    = string
  default = ""
}

variable "redis_port" {
  type    = string
  default = "6379"
}

variable "redis_password" {
  type      = string
  default   = ""
  sensitive = true
}

# Optional: Team guardrail plugin
variable "enable_guardrail" {
  type    = bool
  default = false
}

variable "guardrail_plugin_content" {
  description = "Python source of the custom guardrail plugin"
  type        = string
  default     = ""
}

variable "guardrail_levels" {
  description = "JSON string mapping level name to list of guardrail configs"
  type        = string
  default     = "{}"
}

variable "base_guardrail_level" {
  description = "Default guardrail level for teams without metadata"
  type        = string
  default     = ""
}
