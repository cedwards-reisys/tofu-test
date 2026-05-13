output "vpc_id" { value = module.vpc.vpc_id }
output "vpc_cidr" { value = module.vpc.vpc_cidr }
output "private_subnet_ids" { value = module.vpc.private_subnet_ids }
output "public_subnet_ids" { value = module.vpc.public_subnet_ids }

output "app_role_arn" { value = module.app_iam.role_arn }
output "app_instance_profile_arn" { value = module.app_iam.instance_profile_arn }
output "app_instance_ids" { value = module.ec2.instance_ids }
output "app_launch_template_id" { value = module.ec2.launch_template_id }
output "app_security_group_id" { value = module.ec2.security_group_id }

output "db_endpoint" { value = module.rds.db_endpoint }
output "db_identifier" { value = module.rds.db_identifier }
output "db_security_group_id" { value = module.rds.security_group_id }

output "lambda_function_name" { value = module.lambda.function_name }
output "lambda_function_arn" { value = module.lambda.function_arn }
output "lambda_log_group_name" { value = module.lambda.log_group_name }

output "alerts_topic_arn" { value = module.cloudwatch.sns_topic_arn }
output "alarm_arns" { value = module.cloudwatch.alarm_arns }

output "tags" { value = local.required_tags }
