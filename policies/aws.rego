# Conftest policies run against `tofu show -json <plan>`.
# These express org-wide invariants that should hold before any apply.
package main

required_tags := {"Environment", "ManagedBy"}

# Collect all resource_changes that are being created or updated.
managed_resources[r] {
	r := input.resource_changes[_]
	r.change.actions[_] != "no-op"
	r.change.actions[_] != "delete"
}

# Every taggable resource must carry the required tags.
# Extend this set when you add new resource types to the stack.
taggable_types := {
	"aws_vpc",
	"aws_subnet",
	"aws_internet_gateway",
	"aws_nat_gateway",
	"aws_route_table",
	"aws_security_group",
	"aws_iam_role",
	"aws_instance",
	"aws_launch_template",
	"aws_db_instance",
	"aws_db_subnet_group",
	"aws_db_parameter_group",
	"aws_lambda_function",
	"aws_cloudwatch_log_group",
	"aws_cloudwatch_metric_alarm",
	"aws_sns_topic",
}

deny[msg] {
	r := managed_resources[_]
	taggable_types[r.type]
	provided := object.get(r.change.after, "tags", {})
	missing := required_tags - {k | provided[k]}
	count(missing) > 0
	msg := sprintf("%s missing required tags: %v", [r.address, missing])
}

# EBS root volumes must be encrypted.
deny[msg] {
	r := managed_resources[_]
	r.type == "aws_launch_template"
	bdm := r.change.after.block_device_mappings[_]
	ebs := bdm.ebs[_]
	ebs.encrypted == false
	msg := sprintf("%s has an unencrypted block device mapping", [r.address])
}

# RDS must have storage_encrypted = true.
deny[msg] {
	r := managed_resources[_]
	r.type == "aws_db_instance"
	r.change.after.storage_encrypted == false
	msg := sprintf("%s has storage_encrypted=false", [r.address])
}

# RDS must not be publicly accessible.
deny[msg] {
	r := managed_resources[_]
	r.type == "aws_db_instance"
	r.change.after.publicly_accessible == true
	msg := sprintf("%s has publicly_accessible=true", [r.address])
}

# Lambda must have tracing enabled (X-Ray).
deny[msg] {
	r := managed_resources[_]
	r.type == "aws_lambda_function"
	tc := r.change.after.tracing_config[_]
	tc.mode != "Active"
	msg := sprintf("%s does not have X-Ray tracing (Active)", [r.address])
}

# Lambda must use a currently-supported runtime (mirrors the variable validation
# but catches cases where the module is consumed with an override).
allowed_lambda_runtimes := {
	"python3.11", "python3.12", "python3.13",
	"nodejs20.x", "nodejs22.x",
	"java17", "java21",
	"provided.al2023",
}

deny[msg] {
	r := managed_resources[_]
	r.type == "aws_lambda_function"
	runtime := r.change.after.runtime
	runtime != null
	not allowed_lambda_runtimes[runtime]
	msg := sprintf("%s uses disallowed runtime %q", [r.address, runtime])
}

# EC2 launch templates must enforce IMDSv2.
deny[msg] {
	r := managed_resources[_]
	r.type == "aws_launch_template"
	mo := r.change.after.metadata_options[_]
	mo.http_tokens != "required"
	msg := sprintf("%s must set metadata_options.http_tokens=required (IMDSv2)", [r.address])
}

# CloudWatch log groups must have retention set (not indefinite).
deny[msg] {
	r := managed_resources[_]
	r.type == "aws_cloudwatch_log_group"
	retention := object.get(r.change.after, "retention_in_days", 0)
	retention == 0
	msg := sprintf("%s must set retention_in_days (indefinite retention is not allowed)", [r.address])
}

# SNS topics must be encrypted at rest with a KMS key (alias/aws/sns is fine).
deny[msg] {
	r := managed_resources[_]
	r.type == "aws_sns_topic"
	key := object.get(r.change.after, "kms_master_key_id", "")
	key == ""
	msg := sprintf("%s has no kms_master_key_id set", [r.address])
}
