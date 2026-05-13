terraform {
  required_version = ">= 1.6.0"
  required_providers {
    aws     = { source = "hashicorp/aws", version = "~> 5.70" }
    archive = { source = "hashicorp/archive", version = "~> 2.4" }
    random  = { source = "hashicorp/random", version = "~> 3.6" }
  }
}

locals {
  required_tags = merge(
    { Environment = var.environment, ManagedBy = "opentofu" },
    var.tags,
  )
}

module "vpc" {
  source      = "../vpc"
  name        = "${var.name}-net"
  environment = var.environment
  region      = var.region
  tags        = var.tags
}

# App-layer IAM role (EC2 needs an instance profile).
module "app_iam" {
  source                  = "../iam"
  name                    = "${var.name}-app"
  environment             = var.environment
  trusted_services        = ["ec2.amazonaws.com"]
  create_instance_profile = true

  inline_policies = {
    read-own-logs = jsonencode({
      Version = "2012-10-17"
      Statement = [{
        Effect = "Allow",
        Action = [
          "logs:DescribeLogStreams",
          "logs:GetLogEvents",
        ],
        Resource = "arn:aws:logs:*:*:log-group:/aws/${var.name}/*"
      }]
    })
  }

  tags = var.tags
}

module "ec2" {
  source                = "../ec2"
  name                  = "${var.name}-app"
  environment           = var.environment
  vpc_id                = module.vpc.vpc_id
  subnet_ids            = module.vpc.private_subnet_ids
  instance_profile_name = module.app_iam.instance_profile_name
  instance_count        = var.app_instance_count
  tags                  = var.tags
}

module "rds" {
  source                     = "../rds"
  name                       = "${var.name}-db"
  environment                = var.environment
  vpc_id                     = module.vpc.vpc_id
  subnet_ids                 = module.vpc.private_subnet_ids
  allowed_security_group_ids = [module.ec2.security_group_id]
  tags                       = var.tags
}

module "lambda" {
  source             = "../lambda"
  name               = "${var.name}-fn"
  environment        = var.environment
  subnet_ids         = module.vpc.private_subnet_ids
  security_group_ids = [module.ec2.security_group_id]
  environment_variables = {
    DB_ENDPOINT = module.rds.db_endpoint
  }
  tags = var.tags
}

module "cloudwatch" {
  source      = "../cloudwatch"
  name        = var.name
  environment = var.environment
  log_group_names = [
    "/aws/${var.name}/app",
  ]

  alarms = {
    high-cpu = {
      description         = "EC2 instance CPU above 80%"
      namespace           = "AWS/EC2"
      metric_name         = "CPUUtilization"
      statistic           = "Average"
      period              = 300
      evaluation_periods  = 2
      threshold           = 80
      comparison_operator = "GreaterThanThreshold"
    }
    rds-connections = {
      description         = "RDS connections above 100"
      namespace           = "AWS/RDS"
      metric_name         = "DatabaseConnections"
      statistic           = "Average"
      period              = 300
      evaluation_periods  = 2
      threshold           = 100
      comparison_operator = "GreaterThanThreshold"
      dimensions          = { DBInstanceIdentifier = module.rds.db_identifier }
    }
    lambda-errors = {
      description         = "Lambda error rate"
      namespace           = "AWS/Lambda"
      metric_name         = "Errors"
      statistic           = "Sum"
      period              = 300
      evaluation_periods  = 1
      threshold           = 1
      comparison_operator = "GreaterThanOrEqualToThreshold"
      dimensions          = { FunctionName = module.lambda.function_name }
    }
  }

  tags = var.tags
}
