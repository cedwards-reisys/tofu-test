variables {
  name        = "unit-rds"
  environment = "dev"
  vpc_id      = "vpc-unit"
  subnet_ids  = ["subnet-a", "subnet-b"]
}

run "defaults_valid" {
  module {
    source = "./modules/rds"
  }
  command = plan
}

run "rejects_single_subnet" {
  module {
    source = "./modules/rds"
  }
  command = plan
  variables {
    name        = "unit-rds"
    environment = "dev"
    vpc_id      = "vpc-unit"
    subnet_ids  = ["subnet-only"]
  }
  expect_failures = [var.subnet_ids]
}

run "rejects_unknown_engine" {
  module {
    source = "./modules/rds"
  }
  command = plan
  variables {
    name        = "unit-rds"
    environment = "dev"
    vpc_id      = "vpc-unit"
    subnet_ids  = ["subnet-a", "subnet-b"]
    engine      = "oracle"
  }
  expect_failures = [var.engine]
}

run "rejects_tiny_backup_retention" {
  module {
    source = "./modules/rds"
  }
  command = plan
  variables {
    name                  = "unit-rds"
    environment           = "dev"
    vpc_id                = "vpc-unit"
    subnet_ids            = ["subnet-a", "subnet-b"]
    backup_retention_days = 1
  }
  expect_failures = [var.backup_retention_days]
}

run "rejects_expensive_instance_class" {
  module {
    source = "./modules/rds"
  }
  command = plan
  variables {
    name           = "unit-rds"
    environment    = "dev"
    vpc_id         = "vpc-unit"
    subnet_ids     = ["subnet-a", "subnet-b"]
    instance_class = "db.x2iedn.32xlarge"
  }
  expect_failures = [var.instance_class]
}

run "rejects_bad_master_username" {
  module {
    source = "./modules/rds"
  }
  command = plan
  variables {
    name            = "unit-rds"
    environment     = "dev"
    vpc_id          = "vpc-unit"
    subnet_ids      = ["subnet-a", "subnet-b"]
    master_username = "123-invalid"
  }
  expect_failures = [var.master_username]
}
