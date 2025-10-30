# tf-module-ecs-service

Production-ready ECS service module with task definitions, load balancing, target groups, and auto-scaling.

## Features

- **Fargate Support**: Fully managed container orchestration
- **Load Balancer Integration**: Built-in ALB/NLB target group support
- **Auto-scaling**: CPU and memory-based scaling policies
- **IAM Roles**: Automatic task and execution role creation
- **ECS Exec**: Secure container access for debugging
- **EFS Volumes**: Support for persistent storage
- **Blue/Green Deployments**: Configurable deployment strategies
- **Health Checks**: Customizable target group health checks

## Security Defaults

- Task and execution IAM roles with least privilege
- ECS Exec enabled for debugging with proper permissions
- Network isolation in private subnets by default
- Security group integration

## Usage

### Basic Web Service with Load Balancer

```hcl
module "web_service" {
  source = "./tf-module-ecs-service"

  service_name = "web-app"
  environment  = "production"
  cluster_id   = module.ecs_cluster.cluster_id

  vpc_id              = module.vpc.vpc_id
  subnet_ids          = module.vpc.private_subnet_ids
  security_group_ids  = [aws_security_group.app.id]

  # Task configuration
  task_cpu    = 512
  task_memory = 1024

  container_definitions = jsonencode([
    {
      name      = "app"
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
          "awslogs-group"         = "/ecs/web-app"
          "awslogs-region"        = "us-east-1"
          "awslogs-stream-prefix" = "ecs"
        }
      }
    }
  ])

  # Load balancer integration
  enable_load_balancer = true
  create_target_group  = true
  container_name       = "app"
  container_port       = 80

  target_group_health_check = {
    path                = "/health"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 3
    matcher             = "200"
  }

  # Auto-scaling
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

# Attach target group to load balancer listener
resource "aws_lb_listener_rule" "web" {
  listener_arn = module.alb.listener_arn

  action {
    type             = "forward"
    target_group_arn = module.web_service.target_group_arn
  }

  condition {
    path_pattern {
      values = ["/*"]
    }
  }
}
```

### Service with Existing Target Group

```hcl
# Create ALB with target group
module "alb" {
  source = "./tf-module-alb"

  name        = "app-lb"
  environment = "production"
  vpc_id      = module.vpc.vpc_id
  subnets     = module.vpc.public_subnet_ids

  target_groups = [
    {
      name     = "app-tg"
      port     = 80
      protocol = "HTTP"
      health_check = {
        path = "/health"
      }
    }
  ]
}

# ECS service using existing target group
module "app_service" {
  source = "./tf-module-ecs-service"

  service_name = "app"
  environment  = "production"
  cluster_id   = module.ecs_cluster.cluster_id

  vpc_id             = module.vpc.vpc_id
  subnet_ids         = module.vpc.private_subnet_ids
  security_group_ids = [aws_security_group.app.id]

  task_cpu    = 256
  task_memory = 512

  container_definitions = jsonencode([
    {
      name      = "app"
      image     = "my-app:latest"
      cpu       = 256
      memory    = 512
      essential = true
      portMappings = [{
        containerPort = 8080
        protocol      = "tcp"
      }]
    }
  ])

  # Use existing target group
  enable_load_balancer = true
  target_group_arn     = module.alb.target_group_arns["app-tg"]
  container_name       = "app"
  container_port       = 8080

  tags = {
    Application = "backend"
  }
}
```

### Service with Fargate Spot (Cost Optimization)

```hcl
module "worker_service" {
  source = "./tf-module-ecs-service"

  service_name = "background-worker"
  environment  = "production"
  cluster_id   = module.ecs_cluster.cluster_id

  vpc_id             = module.vpc.vpc_id
  subnet_ids         = module.vpc.private_subnet_ids
  security_group_ids = [aws_security_group.worker.id]

  task_cpu    = 1024
  task_memory = 2048

  container_definitions = jsonencode([
    {
      name      = "worker"
      image     = "my-worker:latest"
      cpu       = 1024
      memory    = 2048
      essential = true
    }
  ])

  # Use Fargate Spot for cost savings (70% off)
  capacity_provider_strategy = [
    {
      capacity_provider = "FARGATE_SPOT"
      weight            = 100
      base              = 0
    }
  ]

  desired_count = 3

  tags = {
    Application = "workers"
    Workload    = "batch"
  }
}
```

### Service with EFS Volume

```hcl
# EFS File System
resource "aws_efs_file_system" "app_data" {
  creation_token = "app-data"
  encrypted      = true

  tags = {
    Name = "app-data"
  }
}

# EFS Mount Targets
resource "aws_efs_mount_target" "app_data" {
  for_each = toset(module.vpc.private_subnet_ids)

  file_system_id  = aws_efs_file_system.app_data.id
  subnet_id       = each.value
  security_groups = [aws_security_group.efs.id]
}

module "app_with_storage" {
  source = "./tf-module-ecs-service"

  service_name = "app-with-storage"
  environment  = "production"
  cluster_id   = module.ecs_cluster.cluster_id

  vpc_id             = module.vpc.vpc_id
  subnet_ids         = module.vpc.private_subnet_ids
  security_group_ids = [aws_security_group.app.id]

  task_cpu    = 512
  task_memory = 1024

  # EFS volume configuration
  volumes = [
    {
      name = "app-data"
      efs_volume_configuration = {
        file_system_id     = aws_efs_file_system.app_data.id
        root_directory     = "/"
        transit_encryption = "ENABLED"
      }
    }
  ]

  container_definitions = jsonencode([
    {
      name      = "app"
      image     = "my-app:latest"
      cpu       = 512
      memory    = 1024
      essential = true

      mountPoints = [
        {
          sourceVolume  = "app-data"
          containerPath = "/data"
          readOnly      = false
        }
      ]
    }
  ])

  tags = {
    Application = "stateful-app"
  }

  depends_on = [aws_efs_mount_target.app_data]
}
```

### Service with Custom IAM Policies

```hcl
# Custom IAM policy for accessing DynamoDB
resource "aws_iam_policy" "dynamodb_access" {
  name = "app-dynamodb-access"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "dynamodb:GetItem",
          "dynamodb:PutItem",
          "dynamodb:Query",
          "dynamodb:Scan"
        ]
        Resource = aws_dynamodb_table.app.arn
      }
    ]
  })
}

module "app_with_permissions" {
  source = "./tf-module-ecs-service"

  service_name = "app"
  environment  = "production"
  cluster_id   = module.ecs_cluster.cluster_id

  vpc_id             = module.vpc.vpc_id
  subnet_ids         = module.vpc.private_subnet_ids
  security_group_ids = [aws_security_group.app.id]

  task_cpu    = 256
  task_memory = 512

  # Attach custom IAM policies to task role
  task_role_policy_arns = [
    aws_iam_policy.dynamodb_access.arn
  ]

  container_definitions = jsonencode([
    {
      name   = "app"
      image  = "my-app:latest"
      cpu    = 256
      memory = 512
    }
  ])

  tags = {
    Application = "api"
  }
}
```

## Auto-Scaling Behavior

The module creates two auto-scaling policies:

1. **CPU-based scaling**: Targets specified CPU utilization percentage
2. **Memory-based scaling**: Targets specified memory utilization percentage

Auto-scaling will use whichever metric triggers first. Common configurations:

**Production API:**
```hcl
enable_autoscaling        = true
autoscaling_min_capacity  = 2  # High availability
autoscaling_max_capacity  = 20
autoscaling_cpu_target    = 70
autoscaling_memory_target = 80
```

**Background Workers:**
```hcl
enable_autoscaling        = true
autoscaling_min_capacity  = 1  # Cost optimization
autoscaling_max_capacity  = 10
autoscaling_cpu_target    = 80  # Can tolerate higher utilization
autoscaling_memory_target = 85
```

## ECS Exec (Debugging)

With ECS Exec enabled, you can access running containers:

```bash
# List tasks
aws ecs list-tasks --cluster production-cluster --service-name web-app

# Execute command in container
aws ecs execute-command \
  --cluster production-cluster \
  --task <task-id> \
  --container app \
  --interactive \
  --command "/bin/sh"
```

## Health Checks

Target group health checks ensure only healthy tasks receive traffic:

```hcl
target_group_health_check = {
  enabled             = true
  path                = "/health"      # Health check endpoint
  interval            = 30             # Check every 30 seconds
  timeout             = 5              # 5 second timeout
  healthy_threshold   = 2              # 2 consecutive successes = healthy
  unhealthy_threshold = 3              # 3 consecutive failures = unhealthy
  matcher             = "200,201"      # HTTP status codes
}
```

## Deployment Strategy

Configure deployment behavior:

```hcl
# Rolling deployment (default)
deployment_maximum_percent         = 200  # Can have 2x tasks during deployment
deployment_minimum_healthy_percent = 100  # Always maintain 100% capacity

# Blue/Green style (safer but slower)
deployment_maximum_percent         = 200
deployment_minimum_healthy_percent = 100
health_check_grace_period_seconds  = 300  # Allow time for app startup

# Canary deployment (requires ALB with weighted targets)
deployment_maximum_percent         = 150
deployment_minimum_healthy_percent = 100
```

## Cost Optimization

### Fargate vs Fargate Spot

| Feature | Fargate | Fargate Spot | Savings |
|---------|---------|--------------|---------|
| Availability | Guaranteed | May be interrupted | - |
| Cost | $0.04048/vCPU/hour | $0.01215/vCPU/hour | ~70% |
| Use Case | Production APIs | Batch jobs, workers | - |

**Recommendation:**
- Production customer-facing: 100% Fargate
- Production background: 70% Spot, 30% Fargate
- Development/Staging: 100% Spot

### Task Sizing

Right-size your tasks to avoid over-provisioning:

```
Task Size = Container Requirements + ~10% overhead
```

**Example:**
- App uses 200 MB memory, 0.2 vCPU
- Task size: 256 CPU, 512 MB memory (smallest Fargate size)

## Requirements

| Name | Version |
|------|---------|
| terraform | >= 1.0 |
| aws | >= 5.0 |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|----------|
| service_name | Name of the ECS service | `string` | n/a | yes |
| environment | Environment name | `string` | n/a | yes |
| cluster_id | ECS cluster ID | `string` | n/a | yes |
| vpc_id | VPC ID | `string` | n/a | yes |
| subnet_ids | List of subnet IDs | `list(string)` | n/a | yes |
| container_definitions | Container definitions JSON | `string` | n/a | yes |
| task_cpu | CPU units for task | `number` | `256` | no |
| task_memory | Memory for task in MB | `number` | `512` | no |
| desired_count | Desired number of tasks | `number` | `1` | no |
| enable_load_balancer | Enable load balancer | `bool` | `false` | no |
| enable_autoscaling | Enable auto-scaling | `bool` | `false` | no |

See [variables.tf](./variables.tf) for complete list.

## Outputs

| Name | Description |
|------|-------------|
| service_id | The ID of the ECS service |
| service_name | The name of the ECS service |
| task_definition_arn | The ARN of the task definition |
| target_group_arn | The ARN of the target group |
| task_role_arn | The ARN of the task IAM role |
| execution_role_arn | The ARN of the execution IAM role |

See [outputs.tf](./outputs.tf) for complete list.

## Module Structure

```
tf-module-ecs-service/
├── main.tf            # Task definition and service
├── iam.tf             # IAM roles and policies
├── load_balancer.tf   # Target group configuration
├── autoscaling.tf     # Auto-scaling policies
├── locals.tf          # Local values
├── variables.tf       # Input variables
├── outputs.tf         # Output values
├── versions.tf        # Provider version constraints
└── README.md          # This file
```

## License

MIT

## Author

Generated with Claude Code
