provider "aws" {
  region = var.region
}

# VPC (assuming already created)
data "aws_vpc" "main" {
  filter {
    name   = "tag:Name"
    values = ["${var.environment}-vpc"]
  }
}

data "aws_subnets" "private" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.main.id]
  }

  filter {
    name   = "tag:Tier"
    values = ["private"]
  }
}

data "aws_subnets" "public" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.main.id]
  }

  filter {
    name   = "tag:Tier"
    values = ["public"]
  }
}

# ECS Cluster
module "ecs_cluster" {
  source = "../../../tf-module-ecs-cluster"

  cluster_name              = "${var.environment}-cluster"
  environment               = var.environment
  enable_container_insights = true

  # Use Fargate Spot for cost savings in non-prod
  default_capacity_provider_strategy = var.environment == "production" ? [
    {
      capacity_provider = "FARGATE"
      weight            = 1
      base              = 1
    }
    ] : [
    {
      capacity_provider = "FARGATE_SPOT"
      weight            = 1
      base              = 0
    }
  ]

  tags = {
    Application = "microservices"
  }
}

# Application Load Balancer
module "alb" {
  source = "../../../tf-module-alb"

  name               = "${var.environment}-alb"
  environment        = var.environment
  vpc_id             = data.aws_vpc.main.id
  subnets            = data.aws_subnets.public.ids
  security_groups    = [aws_security_group.alb.id]
  load_balancer_type = "application"

  tags = {
    Application = "web"
  }
}

# ALB Security Group
resource "aws_security_group" "alb" {
  description = "Security group for ALB"
  name        = "${var.environment}-alb-sg"
  vpc_id      = data.aws_vpc.main.id

  ingress {
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTP from internet"
    from_port   = 80
    protocol    = "tcp"
    to_port     = 80
  }

  ingress {
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTPS from internet"
    from_port   = 443
    protocol    = "tcp"
    to_port     = 443
  }

  egress {
    cidr_blocks = ["0.0.0.0/0"]
    description = "Allow all outbound"
    from_port   = 0
    protocol    = "-1"
    to_port     = 0
  }

  tags = {
    Environment = var.environment
    Name        = "${var.environment}-alb-sg"
  }
}

# Application Security Group
resource "aws_security_group" "app" {
  description = "Security group for ECS tasks"
  name        = "${var.environment}-app-sg"
  vpc_id      = data.aws_vpc.main.id

  ingress {
    description     = "HTTP from ALB"
    from_port       = 80
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
    to_port         = 80
  }

  ingress {
    description     = "App port from ALB"
    from_port       = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
    to_port         = 8080
  }

  egress {
    cidr_blocks = ["0.0.0.0/0"]
    description = "Allow all outbound"
    from_port   = 0
    protocol    = "-1"
    to_port     = 0
  }

  tags = {
    Environment = var.environment
    Name        = "${var.environment}-app-sg"
  }
}

# CloudWatch Log Group
resource "aws_cloudwatch_log_group" "app" {
  name              = "/ecs/${var.environment}/app"
  retention_in_days = 7

  tags = {
    Environment = var.environment
  }
}

# Web Service with Auto-scaling
module "web_service" {
  source = "../../"

  service_name = "${var.environment}-web"
  environment  = var.environment
  cluster_id   = module.ecs_cluster.cluster_id

  vpc_id             = data.aws_vpc.main.id
  subnet_ids         = data.aws_subnets.private.ids
  security_group_ids = [aws_security_group.app.id]

  # Task configuration
  task_cpu    = 512
  task_memory = 1024

  container_definitions = jsonencode([
    {
      name      = "nginx"
      image     = "nginx:latest"
      cpu       = 512
      memory    = 1024
      essential = true

      portMappings = [
        {
          containerPort = 80
          protocol      = "tcp"
        }
      ]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.app.name
          "awslogs-region"        = var.region
          "awslogs-stream-prefix" = "nginx"
        }
      }
    }
  ])

  # Load balancer integration with auto-created target group
  enable_load_balancer = true
  create_target_group  = true
  container_name       = "nginx"
  container_port       = 80

  target_group_health_check = {
    enabled             = true
    healthy_threshold   = 2
    interval            = 30
    matcher             = "200"
    path                = "/"
    timeout             = 5
    unhealthy_threshold = 3
  }

  # Auto-scaling configuration
  enable_autoscaling        = true
  desired_count             = 2
  autoscaling_min_capacity  = 2
  autoscaling_max_capacity  = 10
  autoscaling_cpu_target    = 70
  autoscaling_memory_target = 80

  tags = {
    Application = "web"
  }
}

# ALB Listener
resource "aws_lb_listener" "http" {
  load_balancer_arn = module.alb.lb_arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    target_group_arn = module.web_service.target_group_arn
    type             = "forward"
  }
}

# API Service (without auto-scaling)
module "api_service" {
  source = "../../"

  service_name = "${var.environment}-api"
  environment  = var.environment
  cluster_id   = module.ecs_cluster.cluster_id

  vpc_id             = data.aws_vpc.main.id
  subnet_ids         = data.aws_subnets.private.ids
  security_group_ids = [aws_security_group.app.id]

  # Larger task for API
  task_cpu    = 1024
  task_memory = 2048

  container_definitions = jsonencode([
    {
      name      = "api"
      image     = "my-api:latest"
      cpu       = 1024
      memory    = 2048
      essential = true

      portMappings = [
        {
          containerPort = 8080
          protocol      = "tcp"
        }
      ]

      environment = [
        {
          name  = "ENV"
          value = var.environment
        }
      ]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.app.name
          "awslogs-region"        = var.region
          "awslogs-stream-prefix" = "api"
        }
      }
    }
  ])

  # Load balancer integration
  enable_load_balancer = true
  create_target_group  = true
  container_name       = "api"
  container_port       = 8080

  target_group_health_check = {
    path = "/health"
  }

  desired_count = 2

  tags = {
    Application = "api"
  }
}

# API Listener Rule
resource "aws_lb_listener_rule" "api" {
  listener_arn = aws_lb_listener.http.arn

  action {
    target_group_arn = module.api_service.target_group_arn
    type             = "forward"
  }

  condition {
    path_pattern {
      values = ["/api/*"]
    }
  }
}

# Background Worker (no load balancer, Fargate Spot)
module "worker_service" {
  source = "../../"

  service_name = "${var.environment}-worker"
  environment  = var.environment
  cluster_id   = module.ecs_cluster.cluster_id

  vpc_id             = data.aws_vpc.main.id
  subnet_ids         = data.aws_subnets.private.ids
  security_group_ids = [aws_security_group.app.id]

  task_cpu    = 512
  task_memory = 1024

  container_definitions = jsonencode([
    {
      name      = "worker"
      image     = "my-worker:latest"
      cpu       = 512
      memory    = 1024
      essential = true

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"         = aws_cloudwatch_log_group.app.name
          "awslogs-region"        = var.region
          "awslogs-stream-prefix" = "worker"
        }
      }
    }
  ])

  # Use Fargate Spot for cost savings
  capacity_provider_strategy = [
    {
      capacity_provider = "FARGATE_SPOT"
      weight            = 100
      base              = 0
    }
  ]

  desired_count = 3

  tags = {
    Application = "worker"
    Workload    = "background"
  }
}
