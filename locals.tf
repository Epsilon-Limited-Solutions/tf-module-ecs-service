locals {
  common_tags = merge(
    var.tags,
    {
      Environment = var.environment
      ManagedBy   = "Terraform"
      Module      = "tf-module-ecs-service"
      Name        = var.service_name
    }
  )

  # Use provided role ARNs or create new ones
  task_role_arn      = var.task_role_arn != null ? var.task_role_arn : aws_iam_role.task[0].arn
  execution_role_arn = var.execution_role_arn != null ? var.execution_role_arn : aws_iam_role.execution[0].arn

  # Target group ARN - use provided or created
  target_group_arn = var.enable_load_balancer ? (
    var.target_group_arn != null ? var.target_group_arn : (
      var.create_target_group ? aws_lb_target_group.this[0].arn : null
    )
  ) : null
}
