variables {
  name        = "unit-vpc"
  environment = "dev"
}

run "defaults_valid" {
  module {
    source = "./modules/vpc"
  }
  command = plan

  assert {
    condition     = output.tags.Environment == "dev"
    error_message = "Environment tag should propagate."
  }
  assert {
    condition     = length(output.public_subnet_ids) == 2
    error_message = "Default should produce 2 public subnets."
  }
  assert {
    condition     = length(output.private_subnet_ids) == 2
    error_message = "Default should produce 2 private subnets."
  }
}

run "rejects_invalid_cidr" {
  module {
    source = "./modules/vpc"
  }
  command = plan
  variables {
    name        = "unit-vpc"
    environment = "dev"
    cidr_block  = "not-a-cidr"
  }
  expect_failures = [var.cidr_block]
}

run "rejects_invalid_environment" {
  module {
    source = "./modules/vpc"
  }
  command = plan
  variables {
    name        = "unit-vpc"
    environment = "qa"
  }
  expect_failures = [var.environment]
}

run "nat_can_be_disabled" {
  module {
    source = "./modules/vpc"
  }
  command = plan
  variables {
    name        = "unit-vpc"
    environment = "dev"
    enable_nat  = false
  }
  assert {
    condition     = output.nat_gateway_id == null
    error_message = "nat_gateway_id should be null when enable_nat=false."
  }
}

run "flow_logs_can_be_disabled" {
  module {
    source = "./modules/vpc"
  }
  command = plan
  variables {
    name             = "unit-vpc"
    environment      = "dev"
    enable_flow_logs = false
  }
  assert {
    condition     = output.flow_log_group_name == null
    error_message = "flow_log_group_name should be null when enable_flow_logs=false."
  }
}
