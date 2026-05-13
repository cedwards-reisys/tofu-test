variables {
  name        = "int-iam"
  environment = "staging"
}

run "apply_creates_role" {
  module {
    source = "./modules/iam"
  }
  command = apply
  assert {
    condition     = can(regex("^arn:aws:iam::[0-9]+:role/int-iam-role$", output.role_arn))
    error_message = "role ARN should match the expected IAM role pattern."
  }
}

run "apply_with_instance_profile" {
  module {
    source = "./modules/iam"
  }
  command = apply
  variables {
    name                    = "int-iam"
    environment             = "staging"
    create_instance_profile = true
  }
  assert {
    condition     = can(regex("^arn:aws:iam::[0-9]+:instance-profile/int-iam-profile$", output.instance_profile_arn))
    error_message = "instance profile ARN should match the expected pattern."
  }
}

run "apply_with_inline_policy" {
  module {
    source = "./modules/iam"
  }
  command = apply
  variables {
    name        = "int-iam"
    environment = "staging"
    inline_policies = {
      read-logs = jsonencode({
        Version = "2012-10-17"
        Statement = [{
          Effect   = "Allow"
          Action   = "logs:GetLogEvents"
          Resource = "*"
        }]
      })
    }
  }
  assert {
    condition     = output.role_name == "int-iam-role"
    error_message = "role name should match after inline policy attach."
  }
}

run "apply_multiple_trusted_services" {
  module {
    source = "./modules/iam"
  }
  command = apply
  variables {
    name             = "int-iam"
    environment      = "staging"
    trusted_services = ["ec2.amazonaws.com", "lambda.amazonaws.com"]
  }
  assert {
    condition     = can(regex("^arn:", output.role_arn))
    error_message = "role should apply cleanly with multiple trusted services."
  }
}
