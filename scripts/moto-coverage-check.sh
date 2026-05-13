#!/usr/bin/env bash
# Moto coverage sanity check.
# Walks the plan JSON, extracts the set of AWS services referenced, and
# reports any that Moto does not fully support. This is a heuristic — Moto's
# coverage is partial even for "supported" services. The point is to catch
# the case where a module starts using a brand-new service with no Moto backend.
#
# Usage: moto-coverage-check.sh [path/to/tfplan.json]
set -euo pipefail

PLAN_JSON="${1:-/tmp/tfplan.json}"

if [[ ! -f "${PLAN_JSON}" ]]; then
  echo "error: ${PLAN_JSON} not found; run a plan first" >&2
  exit 2
fi

# Services where Moto has reasonable coverage of the common resource types.
# Edit this list when you've validated new services against your needs.
# See https://docs.getmoto.org/en/latest/docs/services/index.html for the full matrix.
SUPPORTED=(
  s3 iam sts dynamodb ec2 kms cloudwatch logs ssm secretsmanager
  sns sqs lambda events apigateway apigatewayv2 autoscaling
  elb elbv2 rds route53 ecr ecs eks stepfunctions kinesis firehose
  cloudformation cloudfront elasticache efs glue athena
  servicediscovery appconfig organizations
)

supported() {
  local svc="$1"
  for s in "${SUPPORTED[@]}"; do
    [[ "${s}" == "${svc}" ]] && return 0
  done
  return 1
}

# Resource types look like "aws_s3_bucket" → service "s3".
# We treat the first underscore-delimited token after "aws_" as the service.
# Known aliases: the underscore-prefix maps to an AWS service name. Many
# single-token resources (aws_vpc, aws_subnet, aws_instance, ...) are actually
# EC2 service API operations, so they alias to ec2.
declare -A ALIAS=(
  [lb]=elbv2 [alb]=elbv2 [nlb]=elbv2
  [cloudwatch_log_group]=logs
  [cloudwatch_log_stream]=logs
  [cloudwatch_event_rule]=events
  [cloudwatch_event_target]=events
  [cloudwatch_metric_alarm]=cloudwatch
  [cloudwatch_dashboard]=cloudwatch
  [iam_policy]=iam
  [s3control]=s3
  # EC2 service API spans most VPC/compute resources.
  [vpc]=ec2 [subnet]=ec2 [internet_gateway]=ec2 [nat_gateway]=ec2
  [route_table]=ec2 [route]=ec2 [eip]=ec2 [security_group]=ec2
  [vpc_security_group_ingress_rule]=ec2 [vpc_security_group_egress_rule]=ec2
  [instance]=ec2 [launch_template]=ec2 [flow_log]=ec2 [network_interface]=ec2
  # RDS resources.
  [db_instance]=rds [db_subnet_group]=rds [db_parameter_group]=rds
  [db_option_group]=rds [db_cluster]=rds
)

services_in_plan=$(
  # Only consider AWS-provider resources; skip hashicorp/random, hashicorp/archive, etc.
  jq -r '[.resource_changes[]? | select(.type | startswith("aws_")) | .type] | unique | .[]' "${PLAN_JSON}" |
  while read -r rtype; do
    rtype="${rtype#aws_}"
    # Longest alias match first.
    matched=""
    for key in "${!ALIAS[@]}"; do
      if [[ "${rtype}" == "${key}" || "${rtype}" == "${key}_"* ]]; then
        if [[ -z "${matched}" || ${#key} -gt ${#matched} ]]; then
          matched="${key}"
        fi
      fi
    done
    if [[ -n "${matched}" ]]; then
      echo "${ALIAS[$matched]}"
    else
      echo "${rtype%%_*}"
    fi
  done | sort -u
)

missing=()
present=()
for svc in ${services_in_plan}; do
  if supported "${svc}"; then
    present+=("${svc}")
  else
    missing+=("${svc}")
  fi
done

echo "Services referenced in plan: ${services_in_plan[*]:-none}"
echo ""
if [[ ${#present[@]} -gt 0 ]]; then
  echo "  Covered by Moto (best-effort): ${present[*]}"
fi
if [[ ${#missing[@]} -gt 0 ]]; then
  echo ""
  echo "  WARNING: not in the known-supported list: ${missing[*]}" >&2
  echo "  Moto may return 501/NotImplemented for these. Validate manually." >&2
  # Exit non-zero so CI surfaces it; teams can opt out with MOTO_COVERAGE_SOFT=1.
  if [[ "${MOTO_COVERAGE_SOFT:-0}" == "1" ]]; then
    exit 0
  fi
  exit 1
fi
