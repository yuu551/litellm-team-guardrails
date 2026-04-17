# =============================================================================
# CloudWatch Log Group
# =============================================================================
resource "aws_cloudwatch_log_group" "litellm" {
  name              = "/ecs/${var.name_prefix}"
  retention_in_days = 14
}

# =============================================================================
# S3 Bucket for LiteLLM config
# =============================================================================
resource "aws_s3_bucket" "config" {
  bucket_prefix = "${var.name_prefix}-config-"
  force_destroy = true

  tags = { Name = "${var.name_prefix}-config" }
}

resource "aws_s3_bucket_public_access_block" "config" {
  bucket = aws_s3_bucket.config.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_object" "config" {
  bucket  = aws_s3_bucket.config.id
  key     = "config.yaml"
  content = var.litellm_config

  tags = { Name = "${var.name_prefix}-config" }
}

resource "aws_s3_object" "guardrail_plugin" {
  count   = var.enable_guardrail ? 1 : 0
  bucket  = aws_s3_bucket.config.id
  key     = "team_guardrail.py"
  content = var.guardrail_plugin_content

  tags = { Name = "${var.name_prefix}-guardrail-plugin" }
}

# =============================================================================
# ECS Cluster
# =============================================================================
resource "aws_ecs_cluster" "main" {
  name = "${var.name_prefix}-cluster"

  setting {
    name  = "containerInsights"
    value = "enabled"
  }
}

# =============================================================================
# Task Definition
# =============================================================================
locals {
  # Base environment variables (always present)
  # When guardrail is enabled, we download config.yaml ourselves in the startup script
  # to ensure the guardrail plugin file is in the same directory as config.yaml.
  # LiteLLM's S3 config loader downloads to a temp dir, causing the plugin to not be found.
  base_env = concat(
    [{ name = "LITELLM_MASTER_KEY", value = var.litellm_master_key }],
    var.enable_guardrail ? [] : [
      { name = "LITELLM_CONFIG_BUCKET_NAME", value = aws_s3_bucket.config.id },
      { name = "LITELLM_CONFIG_BUCKET_OBJECT_KEY", value = "config.yaml" },
    ]
  )

  # Optional: Database
  db_env = var.database_url != "" ? [
    { name = "DATABASE_URL", value = var.database_url },
    { name = "STORE_MODEL_IN_DB", value = "True" },
  ] : []

  # Optional: Redis
  redis_env = var.redis_host != "" ? [
    { name = "REDIS_HOST", value = var.redis_host },
    { name = "REDIS_PORT", value = var.redis_port },
    { name = "REDIS_PASSWORD", value = var.redis_password },
  ] : []

  # Optional: Team guardrail plugin
  guardrail_env = var.enable_guardrail ? [
    { name = "GUARDRAIL_LEVELS", value = var.guardrail_levels },
    { name = "BASE_GUARDRAIL_LEVEL", value = var.base_guardrail_level },
  ] : []

  all_env = concat(local.base_env, local.db_env, local.redis_env, local.guardrail_env)

  # Container startup: download plugin from S3 if guardrail enabled, then start litellm
  # LiteLLM image uses ENTRYPOINT ["litellm"], so we override entryPoint when running shell commands
  litellm_command = var.enable_guardrail ? [
    "python -c \"import boto3; s3=boto3.client('s3'); b='${aws_s3_bucket.config.id}'; s3.download_file(b, 'config.yaml', '/app/config.yaml'); s3.download_file(b, 'team_guardrail.py', '/app/team_guardrail.py')\" && exec litellm --config /app/config.yaml --port 4000",
  ] : ["--config", "/app/config.yaml", "--port", "4000"]
}

resource "aws_ecs_task_definition" "litellm" {
  family                   = "${var.name_prefix}-task"
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = var.ecs_cpu
  memory                   = var.ecs_memory
  execution_role_arn       = aws_iam_role.execution.arn
  task_role_arn            = aws_iam_role.task.arn

  container_definitions = jsonencode([
    merge(
      {
        name      = "litellm"
        image     = "ghcr.io/berriai/litellm:${var.litellm_version}"
        essential = true

        portMappings = [
          {
            containerPort = 4000
            protocol      = "tcp"
          }
        ]

        environment = local.all_env
        command     = local.litellm_command

        healthCheck = {
          command     = ["CMD-SHELL", "curl -f http://localhost:4000/health/liveliness || exit 1"]
          interval    = 30
          timeout     = 10
          retries     = 5
          startPeriod = 120
        }

        logConfiguration = {
          logDriver = "awslogs"
          options = {
            "awslogs-group"         = aws_cloudwatch_log_group.litellm.name
            "awslogs-region"        = data.aws_region.current.region
            "awslogs-stream-prefix" = "litellm"
          }
        }
      },
      # Override entryPoint only when guardrail plugin needs shell startup
      var.enable_guardrail ? { entryPoint = ["sh", "-c"] } : {}
    )
  ])
}

data "aws_region" "current" {}

# =============================================================================
# ECS Service
# =============================================================================
resource "aws_ecs_service" "litellm" {
  name            = "${var.name_prefix}-service"
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.litellm.arn
  desired_count   = var.desired_count
  launch_type     = "FARGATE"

  health_check_grace_period_seconds = 120

  network_configuration {
    subnets          = var.private_subnet_ids
    security_groups  = [aws_security_group.ecs.id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.litellm.arn
    container_name   = "litellm"
    container_port   = 4000
  }

  depends_on = [aws_lb_listener.http]
}
