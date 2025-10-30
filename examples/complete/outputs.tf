# Cluster Outputs
output "cluster_id" {
  description = "The ID of the ECS cluster"
  value       = module.ecs_cluster.cluster_id
}

output "cluster_name" {
  description = "The name of the ECS cluster"
  value       = module.ecs_cluster.cluster_name
}

# ALB Outputs
output "alb_dns_name" {
  description = "The DNS name of the load balancer"
  value       = module.alb.lb_dns_name
}

output "alb_zone_id" {
  description = "The zone ID of the load balancer"
  value       = module.alb.lb_zone_id
}

# Web Service Outputs
output "web_service_name" {
  description = "The name of the web service"
  value       = module.web_service.service_name
}

output "web_service_id" {
  description = "The ID of the web service"
  value       = module.web_service.service_id
}

output "web_target_group_arn" {
  description = "The ARN of the web target group"
  value       = module.web_service.target_group_arn
}

# API Service Outputs
output "api_service_name" {
  description = "The name of the API service"
  value       = module.api_service.service_name
}

output "api_target_group_arn" {
  description = "The ARN of the API target group"
  value       = module.api_service.target_group_arn
}

# Worker Service Outputs
output "worker_service_name" {
  description = "The name of the worker service"
  value       = module.worker_service.service_name
}

output "worker_service_id" {
  description = "The ID of the worker service"
  value       = module.worker_service.service_id
}
