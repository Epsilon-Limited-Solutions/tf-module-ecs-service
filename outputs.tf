# Service Outputs
output "service_id" {
  description = "The ID of the ECS service"
  value       = aws_ecs_service.this.id
}

output "service_name" {
  description = "The name of the ECS service"
  value       = aws_ecs_service.this.name
}

output "service_cluster" {
  description = "The cluster that the service is running on"
  value       = aws_ecs_service.this.cluster
}

# Task Definition Outputs
output "task_definition_arn" {
  description = "The ARN of the task definition"
  value       = aws_ecs_task_definition.this.arn
}

output "task_definition_family" {
  description = "The family of the task definition"
  value       = aws_ecs_task_definition.this.family
}

output "task_definition_revision" {
  description = "The revision of the task definition"
  value       = aws_ecs_task_definition.this.revision
}

# IAM Role Outputs
output "task_role_arn" {
  description = "The ARN of the task IAM role"
  value       = local.task_role_arn
}

output "task_role_name" {
  description = "The name of the task IAM role"
  value       = var.task_role_arn == null ? aws_iam_role.task[0].name : null
}

output "execution_role_arn" {
  description = "The ARN of the task execution IAM role"
  value       = local.execution_role_arn
}

output "execution_role_name" {
  description = "The name of the task execution IAM role"
  value       = var.execution_role_arn == null ? aws_iam_role.execution[0].name : null
}

# Target Group Outputs
output "target_group_arn" {
  description = "The ARN of the target group"
  value       = local.target_group_arn
}

output "target_group_name" {
  description = "The name of the target group"
  value       = var.create_target_group ? aws_lb_target_group.this[0].name : null
}

# Auto Scaling Outputs
output "autoscaling_target_resource_id" {
  description = "The resource ID of the auto-scaling target"
  value       = var.enable_autoscaling ? aws_appautoscaling_target.this[0].resource_id : null
}

output "autoscaling_cpu_policy_arn" {
  description = "The ARN of the CPU auto-scaling policy"
  value       = var.enable_autoscaling ? aws_appautoscaling_policy.cpu[0].arn : null
}

output "autoscaling_memory_policy_arn" {
  description = "The ARN of the memory auto-scaling policy"
  value       = var.enable_autoscaling ? aws_appautoscaling_policy.memory[0].arn : null
}
