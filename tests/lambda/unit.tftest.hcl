variables {
  name        = "unit-lambda"
  environment = "dev"
}

run "defaults_valid" {
  module {
    source = "./modules/lambda"
  }
  command = plan
}

run "rejects_eol_runtime" {
  module {
    source = "./modules/lambda"
  }
  command = plan
  variables {
    name        = "unit-lambda"
    environment = "dev"
    runtime     = "python3.8"
  }
  expect_failures = [var.runtime]
}

run "rejects_bad_memory" {
  module {
    source = "./modules/lambda"
  }
  command = plan
  variables {
    name        = "unit-lambda"
    environment = "dev"
    memory_size = 64
  }
  expect_failures = [var.memory_size]
}

run "rejects_bad_timeout" {
  module {
    source = "./modules/lambda"
  }
  command = plan
  variables {
    name        = "unit-lambda"
    environment = "dev"
    timeout     = 0
  }
  expect_failures = [var.timeout]
}

run "rejects_invalid_log_retention" {
  module {
    source = "./modules/lambda"
  }
  command = plan
  variables {
    name               = "unit-lambda"
    environment        = "dev"
    log_retention_days = 100
  }
  expect_failures = [var.log_retention_days]
}
