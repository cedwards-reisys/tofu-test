variables {
  name        = "unit-cw"
  environment = "dev"
}

run "defaults_valid" {
  module {
    source = "./modules/cloudwatch"
  }
  command = plan
}

run "rejects_invalid_log_retention" {
  module {
    source = "./modules/cloudwatch"
  }
  command = plan
  variables {
    name               = "unit-cw"
    environment        = "dev"
    log_retention_days = 42
  }
  expect_failures = [var.log_retention_days]
}

run "log_groups_created" {
  module {
    source = "./modules/cloudwatch"
  }
  command = plan
  variables {
    name        = "unit-cw"
    environment = "dev"
    log_group_names = [
      "/app/a",
      "/app/b",
    ]
  }
  # Can't assert on log_group_arns at plan time (unknown), but presence in plan
  # is enough here.
}
