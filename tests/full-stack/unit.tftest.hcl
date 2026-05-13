variables {
  name        = "unit-fs"
  environment = "dev"
}

run "plans_cleanly" {
  command = plan
  assert {
    condition     = output.tags.Environment == "dev"
    error_message = "Environment should propagate to root output."
  }
}

run "rejects_uppercase_name" {
  command = plan
  variables {
    name        = "BAD"
    environment = "dev"
  }
  expect_failures = [var.name]
}

run "rejects_qa_environment" {
  command = plan
  variables {
    name        = "unit-fs"
    environment = "qa"
  }
  expect_failures = [var.environment]
}
