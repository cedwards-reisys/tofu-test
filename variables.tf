variable "region" {
  type    = string
  default = "us-east-2"
}

variable "moto_endpoint" {
  type        = string
  description = "URL of moto_server. Point at a different host if running outside the container."
  default     = "http://localhost:5000"
}

variable "name" {
  type    = string
  default = "demo"
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,20}$", var.name))
    error_message = "name must be lowercase, 2-21 chars."
  }
}

variable "environment" {
  type    = string
  default = "dev"
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, staging, prod."
  }
}

variable "tags" {
  type = map(string)
  default = {
    Owner   = "platform"
    Project = "tofu-test"
  }
}
