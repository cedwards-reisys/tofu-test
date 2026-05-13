output "vpc_id" { value = module.stack.vpc_id }
output "vpc_cidr" { value = module.stack.vpc_cidr }
output "private_subnet_ids" { value = module.stack.private_subnet_ids }
output "public_subnet_ids" { value = module.stack.public_subnet_ids }

output "app_role_arn" { value = module.stack.app_role_arn }
output "app_instance_profile_arn" { value = module.stack.app_instance_profile_arn }
output "app_instance_ids" { value = module.stack.app_instance_ids }
output "app_launch_template_id" { value = module.stack.app_launch_template_id }
output "app_security_group_id" { value = module.stack.app_security_group_id }

output "db_endpoint" { value = module.stack.db_endpoint }
output "db_identifier" { value = module.stack.db_identifier }

output "lambda_function_name" { value = module.stack.lambda_function_name }
output "lambda_function_arn" { value = module.stack.lambda_function_arn }

output "alerts_topic_arn" { value = module.stack.alerts_topic_arn }
output "alarm_arns" { value = module.stack.alarm_arns }

output "tags" { value = module.stack.tags }
