terraform {
  required_version = ">= 1.5"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# =============================================================================
# Config template
# =============================================================================
locals {
  litellm_config = templatefile("${path.module}/config/config.yaml.tpl", {
    aws_region       = var.aws_region
    enable_rds       = var.enable_rds
    enable_redis     = var.enable_redis
    redis_host       = var.enable_redis ? module.redis[0].host : ""
    redis_port       = var.enable_redis ? module.redis[0].port : ""
    redis_password   = var.enable_redis ? module.redis[0].password : ""
    enable_guardrail = var.enable_guardrail
  })

  # Build JSON mapping: level name -> list of {guardrailIdentifier, guardrailVersion}
  # Team-to-level assignment is managed via LiteLLM team metadata, not here.
  guardrail_levels = var.enable_guardrail ? jsonencode({
    for name, _ in var.guardrails :
    name => [{
      guardrailIdentifier = module.guardrail[0].guardrails[name].id
      guardrailVersion    = module.guardrail[0].guardrails[name].version
    }]
  }) : "{}"
}

# =============================================================================
# Modules
# =============================================================================
module "network" {
  source      = "./modules/network"
  name_prefix = var.name_prefix
}

module "ecs" {
  source = "./modules/ecs"

  name_prefix        = var.name_prefix
  vpc_id             = module.network.vpc_id
  public_subnet_ids  = module.network.public_subnet_ids
  private_subnet_ids = module.network.private_subnet_ids

  litellm_version    = var.litellm_version
  litellm_master_key = var.litellm_master_key
  litellm_config     = local.litellm_config

  ecs_cpu       = var.ecs_cpu
  ecs_memory    = var.ecs_memory
  desired_count = var.desired_count

  database_url   = var.enable_rds ? module.rds[0].database_url : ""
  redis_host     = var.enable_redis ? module.redis[0].host : ""
  redis_port     = var.enable_redis ? module.redis[0].port : ""
  redis_password = var.enable_redis ? module.redis[0].password : ""

  # Team guardrail plugin
  enable_guardrail         = var.enable_guardrail
  guardrail_plugin_content = var.enable_guardrail ? file("${path.module}/../custom_guardrail/team_guardrail.py") : ""
  guardrail_levels         = local.guardrail_levels
  base_guardrail_level     = var.base_guardrail
}

module "rds" {
  count  = var.enable_rds ? 1 : 0
  source = "./modules/rds"

  name_prefix           = var.name_prefix
  vpc_id                = module.network.vpc_id
  private_subnet_ids    = module.network.private_subnet_ids
  ecs_security_group_id = module.ecs.ecs_security_group_id
}

module "redis" {
  count  = var.enable_redis ? 1 : 0
  source = "./modules/redis"

  name_prefix           = var.name_prefix
  vpc_id                = module.network.vpc_id
  private_subnet_ids    = module.network.private_subnet_ids
  ecs_security_group_id = module.ecs.ecs_security_group_id
}

module "guardrail" {
  count  = var.enable_guardrail ? 1 : 0
  source = "./modules/guardrail"

  name_prefix = var.name_prefix
  guardrails  = var.guardrails
}
