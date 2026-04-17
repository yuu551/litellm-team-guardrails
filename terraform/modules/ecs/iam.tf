# =============================================================================
# ECS Execution Role (pull images, push logs, get secrets)
# =============================================================================
data "aws_iam_policy_document" "ecs_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "execution" {
  name               = "${var.name_prefix}-ecs-execution"
  assume_role_policy = data.aws_iam_policy_document.ecs_assume.json
}

resource "aws_iam_role_policy_attachment" "execution_managed" {
  role       = aws_iam_role.execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

# =============================================================================
# ECS Task Role (application runtime permissions)
# =============================================================================
resource "aws_iam_role" "task" {
  name               = "${var.name_prefix}-ecs-task"
  assume_role_policy = data.aws_iam_policy_document.ecs_assume.json
}

data "aws_iam_policy_document" "bedrock_access" {
  # Reference: guidance-for-multi-provider-generative-ai-gateway-on-aws
  statement {
    sid       = "BedrockAccess"
    actions   = ["bedrock:*"]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "task_bedrock" {
  name   = "bedrock-access"
  role   = aws_iam_role.task.id
  policy = data.aws_iam_policy_document.bedrock_access.json
}

data "aws_iam_policy_document" "s3_config_access" {
  statement {
    sid = "S3ConfigRead"
    actions = [
      "s3:GetObject",
      "s3:ListBucket",
    ]
    resources = [
      aws_s3_bucket.config.arn,
      "${aws_s3_bucket.config.arn}/*",
    ]
  }
}

resource "aws_iam_role_policy" "task_s3_config" {
  name   = "s3-config-access"
  role   = aws_iam_role.task.id
  policy = data.aws_iam_policy_document.s3_config_access.json
}
