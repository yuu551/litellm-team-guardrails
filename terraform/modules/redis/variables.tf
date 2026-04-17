variable "name_prefix" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "private_subnet_ids" {
  type = list(string)
}

variable "ecs_security_group_id" {
  description = "ECS service SG to allow inbound from"
  type        = string
}

variable "node_type" {
  type    = string
  default = "cache.t3.micro"
}
