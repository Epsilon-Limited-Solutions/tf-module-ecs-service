# Task Execution Role (for pulling images, writing logs)
resource "aws_iam_role" "execution" {
  count = var.execution_role_arn == null ? 1 : 0

  assume_role_policy = jsonencode({
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
      }
    ]
    Version = "2012-10-17"
  })

  name = "${var.service_name}-execution-role"

  tags = merge(
    local.common_tags,
    {
      Name = "${var.service_name}-execution-role"
    }
  )
}

# Attach ECS task execution policy
resource "aws_iam_role_policy_attachment" "execution" {
  count = var.execution_role_arn == null ? 1 : 0

  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
  role       = aws_iam_role.execution[0].name
}

# Task Role (for application permissions)
resource "aws_iam_role" "task" {
  count = var.task_role_arn == null ? 1 : 0

  assume_role_policy = jsonencode({
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
      }
    ]
    Version = "2012-10-17"
  })

  name = "${var.service_name}-task-role"

  tags = merge(
    local.common_tags,
    {
      Name = "${var.service_name}-task-role"
    }
  )
}

# Attach custom policies to task role
resource "aws_iam_role_policy_attachment" "task" {
  for_each = var.task_role_arn == null ? toset(var.task_role_policy_arns) : []

  policy_arn = each.value
  role       = aws_iam_role.task[0].name
}

# Policy for ECS Exec (if enabled)
resource "aws_iam_role_policy" "ecs_exec" {
  count = var.enable_execute_command && var.task_role_arn == null ? 1 : 0

  name = "${var.service_name}-ecs-exec-policy"
  role = aws_iam_role.task[0].id

  policy = jsonencode({
    Statement = [
      {
        Action = [
          "ssmmessages:CreateControlChannel",
          "ssmmessages:CreateDataChannel",
          "ssmmessages:OpenControlChannel",
          "ssmmessages:OpenDataChannel"
        ]
        Effect   = "Allow"
        Resource = "*"
      }
    ]
    Version = "2012-10-17"
  })
}
