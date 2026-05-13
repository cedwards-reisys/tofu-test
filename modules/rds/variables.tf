variable "name" {
  type = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,40}$", var.name))
    error_message = "name must be lowercase, 2-41 chars."
  }
}

variable "environment" {
  type = string
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, staging, prod."
  }
}

variable "vpc_id" {
  type = string
}

variable "subnet_ids" {
  type = list(string)
  validation {
    condition     = length(var.subnet_ids) >= 2
    error_message = "RDS subnet group needs at least two subnets in different AZs."
  }
}

variable "allowed_security_group_ids" {
  type        = list(string)
  default     = []
  description = "Source SG IDs that may connect to the DB on var.port."
}

variable "engine" {
  type    = string
  default = "postgres"
  validation {
    condition     = contains(["postgres", "mysql", "mariadb"], var.engine)
    error_message = "engine must be postgres, mysql, or mariadb."
  }
}

variable "engine_version" {
  type    = string
  default = "16.3"
}

variable "parameter_group_family" {
  type    = string
  default = "postgres16"
}

variable "instance_class" {
  type    = string
  default = "db.t3.micro"
  validation {
    condition     = can(regex("^db\\.(t3|t4g|m5|r5)\\.", var.instance_class))
    error_message = "instance_class must be an approved db.(t3|t4g|m5|r5).* shape."
  }
}

variable "allocated_storage" {
  type    = number
  default = 20
  validation {
    condition     = var.allocated_storage >= 20 && var.allocated_storage <= 1000
    error_message = "allocated_storage must be 20-1000 GiB."
  }
}

variable "max_allocated_storage" {
  type    = number
  default = 100
}

variable "master_username" {
  type    = string
  default = "appuser"
  validation {
    condition     = can(regex("^[a-z][a-z0-9_]{2,15}$", var.master_username))
    error_message = "master_username must start with a letter, 3-16 chars, [a-z0-9_]."
  }
}

variable "port" {
  type    = number
  default = 5432
}

variable "backup_retention_days" {
  type    = number
  default = 7
  validation {
    condition     = var.backup_retention_days >= 7 && var.backup_retention_days <= 35
    error_message = "backup_retention_days must be 7-35."
  }
}

variable "deletion_protection" {
  type    = bool
  default = true
}

variable "skip_final_snapshot" {
  type    = bool
  default = false
}

variable "log_exports" {
  type    = list(string)
  default = ["postgresql"]
}

variable "parameters" {
  type = list(object({
    name  = string
    value = string
  }))
  default = []
}

variable "tags" {
  type    = map(string)
  default = {}
}
