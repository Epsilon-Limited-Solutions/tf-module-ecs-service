# Target Group
resource "aws_lb_target_group" "this" {
  count = var.create_target_group ? 1 : 0

  deregistration_delay = var.deregistration_delay
  name                 = "${var.service_name}-tg"
  port                 = var.container_port
  protocol             = var.target_group_protocol
  target_type          = "ip"
  vpc_id               = var.vpc_id

  health_check {
    enabled             = var.target_group_health_check.enabled
    healthy_threshold   = var.target_group_health_check.healthy_threshold
    interval            = var.target_group_health_check.interval
    matcher             = var.target_group_health_check.matcher
    path                = var.target_group_health_check.path
    port                = var.target_group_health_check.port
    protocol            = var.target_group_health_check.protocol
    timeout             = var.target_group_health_check.timeout
    unhealthy_threshold = var.target_group_health_check.unhealthy_threshold
  }

  tags = merge(
    local.common_tags,
    {
      Name = "${var.service_name}-tg"
    }
  )

  lifecycle {
    create_before_destroy = true
  }
}
