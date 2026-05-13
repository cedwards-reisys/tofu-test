#!/usr/bin/env bash
# Scaffold a new module under modules/<name>/ with matching test files.
# Usage:  new-module my-vpc
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "usage: new-module <name>" >&2
  echo "  name must be lowercase letters, digits, and dashes (2-50 chars)" >&2
  exit 2
fi

NAME="$1"
if ! [[ "${NAME}" =~ ^[a-z][a-z0-9-]{1,49}$ ]]; then
  echo "error: invalid module name '${NAME}'" >&2
  echo "  must match ^[a-z][a-z0-9-]{1,49}\$" >&2
  exit 2
fi

# Resolve project root — supports running from the container or the host.
if [[ -n "${WORKDIR:-}" && -d "${WORKDIR}/modules" ]]; then
  ROOT="${WORKDIR}"
else
  ROOT="$(cd "$(dirname "$0")/.." && pwd)"
fi

MOD_DIR="${ROOT}/modules/${NAME}"
TEST_DIR="${ROOT}/tests/${NAME}"

if [[ -d "${MOD_DIR}" ]]; then
  echo "error: ${MOD_DIR} already exists" >&2
  exit 1
fi

mkdir -p "${MOD_DIR}" "${TEST_DIR}"

cat >"${MOD_DIR}/main.tf" <<EOF
terraform {
  required_version = ">= 1.6.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.70"
    }
  }
}

locals {
  required_tags = merge(
    {
      Name        = var.name
      Environment = var.environment
      ManagedBy   = "opentofu"
    },
    var.tags,
  )
}

# TODO: define your resources here.
EOF

cat >"${MOD_DIR}/variables.tf" <<'EOF'
variable "name" {
  type        = string
  description = "Base name for all resources."
  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,61}[a-z0-9]$", var.name))
    error_message = "name must be lowercase, 3-63 chars."
  }
}

variable "environment" {
  type        = string
  description = "Deployment environment."
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, staging, prod."
  }
}

variable "tags" {
  type        = map(string)
  description = "Additional tags merged onto all resources."
  default     = {}
}
EOF

cat >"${MOD_DIR}/outputs.tf" <<'EOF'
output "tags" {
  value       = local.required_tags
  description = "Effective tag set."
}
EOF

cat >"${TEST_DIR}/unit.tftest.hcl" <<EOF
# Unit tests — plan-only. Add assertions as the module grows.

variables {
  name        = "${NAME}-unit"
  environment = "dev"
}

run "tags_propagate" {
  command = plan

  assert {
    condition     = module.${NAME}.tags.Environment == "dev"
    error_message = "Environment tag should propagate."
  }
}
EOF

cat >"${TEST_DIR}/integration.tftest.hcl" <<EOF
# Integration tests — apply against moto. Fill in resource-specific assertions.

variables {
  name        = "${NAME}-int"
  environment = "staging"
}

run "apply_succeeds" {
  command = apply

  assert {
    condition     = module.${NAME}.tags.ManagedBy == "opentofu"
    error_message = "Applied module must emit ManagedBy tag."
  }
}
EOF

echo "Created:"
printf "  %s\n" \
  "${MOD_DIR}/main.tf" \
  "${MOD_DIR}/variables.tf" \
  "${MOD_DIR}/outputs.tf" \
  "${TEST_DIR}/unit.tftest.hcl" \
  "${TEST_DIR}/integration.tftest.hcl"
echo ""
echo "Next steps:"
echo "  1. Define resources in modules/${NAME}/main.tf"
echo "  2. Wire the module into the root main.tf"
echo "  3. Run: make test"
echo "  4. Once stable, baseline the plan: make update-snapshot"
