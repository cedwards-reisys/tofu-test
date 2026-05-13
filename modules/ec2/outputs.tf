output "security_group_id" {
  value = aws_security_group.this.id
}

output "launch_template_id" {
  value = aws_launch_template.this.id
}

output "launch_template_latest_version" {
  value = aws_launch_template.this.latest_version
}

output "instance_ids" {
  value = aws_instance.this[*].id
}

output "instance_arns" {
  value = aws_instance.this[*].arn
}

output "tags" {
  value = local.required_tags
}
