variables {
  name        = "unit-iam"
  environment = "dev"
}

run "defaults_ec2_trust" {
  module {
    source = "./modules/iam"
  }
  command = plan
  assert {
    condition     = output.tags.ManagedBy == "opentofu"
    error_message = "ManagedBy tag should propagate."
  }
}

run "rejects_zero_trusted_services" {
  module {
    source = "./modules/iam"
  }
  command = plan
  variables {
    name             = "unit-iam"
    environment      = "dev"
    trusted_services = []
  }
  expect_failures = [var.trusted_services]
}

run "rejects_bad_session_duration" {
  module {
    source = "./modules/iam"
  }
  command = plan
  variables {
    name                 = "unit-iam"
    environment          = "dev"
    max_session_duration = 60
  }
  expect_failures = [var.max_session_duration]
}

run "instance_profile_opt_in" {
  module {
    source = "./modules/iam"
  }
  command = plan
  variables {
    name                    = "unit-iam"
    environment             = "dev"
    create_instance_profile = false
  }
  assert {
    condition     = output.instance_profile_arn == null
    error_message = "instance_profile_arn should be null when not created."
  }
}
