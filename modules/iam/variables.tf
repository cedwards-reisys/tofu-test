variable "name" {
  type = string
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,50}$", var.name))
    error_message = "name must be lowercase, 2-51 chars."
  }
}

variable "environment" {
  type = string
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, staging, prod."
  }
}

variable "trusted_services" {
  type        = list(string)
  description = "AWS service principals that may assume this role (e.g. ec2.amazonaws.com)."
  default     = ["ec2.amazonaws.com"]
  validation {
    condition     = length(var.trusted_services) > 0
    error_message = "at least one trusted service is required."
  }
}

variable "inline_policies" {
  type        = map(string)
  description = "Map of inline policy name → JSON document."
  default     = {}
}

variable "managed_policy_arns" {
  type        = list(string)
  description = "AWS-managed policy ARNs to attach."
  default     = []
}

variable "max_session_duration" {
  type    = number
  default = 3600
  validation {
    condition     = var.max_session_duration >= 3600 && var.max_session_duration <= 43200
    error_message = "max_session_duration must be 3600-43200 seconds."
  }
}

variable "create_instance_profile" {
  type    = bool
  default = false
}

variable "tags" {
  type    = map(string)
  default = {}
}
