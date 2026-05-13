terraform {
  required_version = ">= 1.6.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.70"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

locals {
  required_tags = merge(
    { Environment = var.environment, ManagedBy = "opentofu" },
    var.tags,
  )

  # Enforce TLS in transit. Parameter name differs per engine.
  tls_param_name = var.engine == "postgres" ? "rds.force_ssl" : "require_secure_transport"

  # Drop any user override of the TLS param so the static block below is authoritative.
  user_params_filtered = [for p in var.parameters : p if p.name != local.tls_param_name]
}

resource "random_password" "master" {
  length           = 20
  special          = true
  override_special = "_!%^"
}

resource "aws_security_group" "this" {
  name        = "${var.name}-rds-sg"
  description = "RDS security group for ${var.name}"
  vpc_id      = var.vpc_id
  tags        = merge(local.required_tags, { Name = "${var.name}-rds-sg" })
}

resource "aws_vpc_security_group_ingress_rule" "from_app" {
  # Index-keyed map: SG IDs are often apply-time-known (module outputs), so toset() fails at plan.
  for_each                     = { for i, sg in var.allowed_security_group_ids : tostring(i) => sg }
  security_group_id            = aws_security_group.this.id
  description                  = "DB ingress from app SG"
  ip_protocol                  = "tcp"
  from_port                    = var.port
  to_port                      = var.port
  referenced_security_group_id = each.value
}

resource "aws_db_subnet_group" "this" {
  name       = "${var.name}-subnets"
  subnet_ids = var.subnet_ids
  tags       = merge(local.required_tags, { Name = "${var.name}-subnets" })
}

resource "aws_db_parameter_group" "this" {
  name   = "${var.name}-params"
  family = var.parameter_group_family
  tags   = local.required_tags

  # Static TLS parameter — keeps it visible to static analysis (checkov CKV2_AWS_69).
  parameter {
    name  = local.tls_param_name
    value = "1"
  }

  dynamic "parameter" {
    for_each = local.user_params_filtered
    content {
      name  = parameter.value.name
      value = parameter.value.value
    }
  }
}

resource "aws_db_instance" "this" {
  identifier     = var.name
  engine         = var.engine
  engine_version = var.engine_version
  instance_class = var.instance_class

  allocated_storage     = var.allocated_storage
  max_allocated_storage = var.max_allocated_storage
  storage_type          = "gp3"
  storage_encrypted     = true

  db_name  = replace(var.name, "-", "_")
  username = var.master_username
  password = random_password.master.result
  port     = var.port

  vpc_security_group_ids = [aws_security_group.this.id]
  db_subnet_group_name   = aws_db_subnet_group.this.name
  parameter_group_name   = aws_db_parameter_group.this.name
  publicly_accessible    = false

  backup_retention_period = var.backup_retention_days
  backup_window           = "03:00-04:00"
  maintenance_window      = "sun:04:00-sun:05:00"

  deletion_protection       = var.deletion_protection
  skip_final_snapshot       = var.skip_final_snapshot
  final_snapshot_identifier = var.skip_final_snapshot ? null : "${var.name}-final"

  auto_minor_version_upgrade = true
  copy_tags_to_snapshot      = true

  performance_insights_enabled = true
  monitoring_interval          = 60

  enabled_cloudwatch_logs_exports = var.log_exports

  tags = merge(local.required_tags, { Name = var.name })
}
