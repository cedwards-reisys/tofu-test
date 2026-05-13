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

variable "log_group_names" {
  type    = list(string)
  default = []
}

variable "log_retention_days" {
  type    = number
  default = 365
  validation {
    condition     = contains([1, 3, 5, 7, 14, 30, 60, 90, 180, 365, 400, 545, 731, 1827, 3653], var.log_retention_days)
    error_message = "log_retention_days must be a valid CloudWatch retention value."
  }
}

variable "alarms" {
  type = map(object({
    description         = string
    namespace           = string
    metric_name         = string
    statistic           = string
    period              = number
    evaluation_periods  = number
    threshold           = number
    comparison_operator = string
    dimensions          = optional(map(string), {})
  }))
  default = {}
}

variable "dashboard_body" {
  type    = string
  default = null
}

variable "tags" {
  type    = map(string)
  default = {}
}
