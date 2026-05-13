variables {
  name        = "int-rds"
  environment = "staging"
}

run "setup_vpc" {
  module {
    source = "./modules/vpc"
  }
  command = apply
  variables {
    name        = "int-rds-net"
    environment = "staging"
  }
}

run "apply_creates_instance" {
  module {
    source = "./modules/rds"
  }
  command = apply
  variables {
    name                = "int-rds"
    environment         = "staging"
    vpc_id              = run.setup_vpc.vpc_id
    subnet_ids          = run.setup_vpc.private_subnet_ids
    skip_final_snapshot = true
    deletion_protection = false
  }
  assert {
    condition     = output.db_identifier == "int-rds"
    error_message = "db_identifier should match input name."
  }
  assert {
    condition     = can(regex("^arn:aws:rds:", output.db_arn))
    error_message = "db_arn should be an RDS ARN."
  }
}

run "apply_creates_subnet_group" {
  module {
    source = "./modules/rds"
  }
  command = apply
  variables {
    name                = "int-rds-sg"
    environment         = "staging"
    vpc_id              = run.setup_vpc.vpc_id
    subnet_ids          = run.setup_vpc.private_subnet_ids
    skip_final_snapshot = true
    deletion_protection = false
  }
  assert {
    condition     = output.subnet_group_name == "int-rds-sg-subnets"
    error_message = "Subnet group name should be <name>-subnets."
  }
}

run "apply_with_custom_parameters" {
  module {
    source = "./modules/rds"
  }
  command = apply
  variables {
    name                = "int-rds-params"
    environment         = "staging"
    vpc_id              = run.setup_vpc.vpc_id
    subnet_ids          = run.setup_vpc.private_subnet_ids
    skip_final_snapshot = true
    deletion_protection = false
    parameters = [
      { name = "log_min_duration_statement", value = "1000" },
    ]
  }
  assert {
    condition     = output.parameter_group_name == "int-rds-params-params"
    error_message = "Parameter group name should be <name>-params."
  }
}

run "apply_mysql_engine" {
  module {
    source = "./modules/rds"
  }
  command = apply
  variables {
    name                   = "int-rds-mysql"
    environment            = "staging"
    vpc_id                 = run.setup_vpc.vpc_id
    subnet_ids             = run.setup_vpc.private_subnet_ids
    engine                 = "mysql"
    engine_version         = "8.0.39"
    parameter_group_family = "mysql8.0"
    port                   = 3306
    log_exports            = ["error", "general"]
    skip_final_snapshot    = true
    deletion_protection    = false
  }
  assert {
    condition     = output.db_port == 3306
    error_message = "MySQL should use port 3306."
  }
}
