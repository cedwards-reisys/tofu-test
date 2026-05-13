# End-to-end apply of the composite stack.
# This is the most expensive test — it stands up ~40 resources via moto.

variables {
  name        = "int-fs"
  environment = "staging"
}

run "apply_full_stack" {
  command = apply
  assert {
    condition     = can(regex("^vpc-", output.vpc_id))
    error_message = "VPC should be created."
  }
  assert {
    condition     = length(output.private_subnet_ids) == 2
    error_message = "Should have 2 private subnets."
  }
  assert {
    condition     = length(output.app_instance_ids) == 2
    error_message = "Default app_instance_count=2 should produce 2 instances."
  }
  assert {
    condition     = can(regex("^arn:aws:iam::[0-9]+:role/", output.app_role_arn))
    error_message = "App IAM role should be created."
  }
  assert {
    condition     = output.app_instance_profile_arn != null
    error_message = "App instance profile should be created."
  }
  assert {
    condition     = output.db_identifier == "int-fs-db"
    error_message = "RDS identifier should be <name>-db."
  }
  assert {
    condition     = output.lambda_function_name == "int-fs-fn"
    error_message = "Lambda name should be <name>-fn."
  }
  assert {
    condition     = can(regex("^arn:aws:sns:", output.alerts_topic_arn))
    error_message = "Alerts SNS topic should be created."
  }
  assert {
    condition     = length(output.alarm_arns) == 3
    error_message = "Full-stack should wire 3 alarms (cpu, rds-connections, lambda-errors)."
  }
}

run "tags_propagate_across_modules" {
  command = apply
  assert {
    condition     = output.tags.ManagedBy == "opentofu"
    error_message = "ManagedBy should propagate to the root tag set."
  }
  assert {
    condition     = output.tags.Environment == "staging"
    error_message = "Environment should propagate to the root tag set."
  }
}

run "scale_instance_count" {
  command = apply
  variables {
    name               = "int-fs"
    environment        = "staging"
    app_instance_count = 3
  }
  assert {
    condition     = length(output.app_instance_ids) == 3
    error_message = "app_instance_count=3 should produce 3 instances."
  }
}
