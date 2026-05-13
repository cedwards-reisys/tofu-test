variable "name" {
  type = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,60}$", var.name))
    error_message = "name must be lowercase, 2-61 chars."
  }
}

variable "environment" {
  type = string
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, staging, prod."
  }
}

variable "runtime" {
  type    = string
  default = "python3.12"
  validation {
    condition = contains([
      "python3.11", "python3.12", "python3.13",
      "nodejs20.x", "nodejs22.x",
      "java17", "java21",
      "provided.al2023",
    ], var.runtime)
    error_message = "runtime must be a currently-supported AWS Lambda runtime."
  }
}

variable "handler" {
  type    = string
  default = "handler.handler"
}

variable "memory_size" {
  type    = number
  default = 128
  validation {
    condition     = var.memory_size >= 128 && var.memory_size <= 10240
    error_message = "memory_size must be 128-10240 MB."
  }
}

variable "timeout" {
  type    = number
  default = 10
  validation {
    condition     = var.timeout >= 1 && var.timeout <= 900
    error_message = "timeout must be 1-900 seconds."
  }
}

variable "reserved_concurrency" {
  type    = number
  default = -1
}

variable "log_retention_days" {
  type    = number
  default = 365
  validation {
    condition     = contains([1, 3, 5, 7, 14, 30, 60, 90, 180, 365, 400, 545, 731, 1827, 3653], var.log_retention_days)
    error_message = "log_retention_days must be a valid CloudWatch retention value."
  }
}

variable "source_dir" {
  type        = string
  description = "Override the directory that is zipped for the function. Defaults to modules/lambda/src."
  default     = null
}

variable "subnet_ids" {
  type        = list(string)
  default     = []
  description = "If set, the function is attached to a VPC."
}

variable "security_group_ids" {
  type    = list(string)
  default = []
}

variable "environment_variables" {
  type    = map(string)
  default = {}
}

variable "tags" {
  type    = map(string)
  default = {}
}
