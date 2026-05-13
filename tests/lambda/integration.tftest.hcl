variables {
  name        = "int-lambda"
  environment = "staging"
}

run "apply_creates_function" {
  module {
    source = "./modules/lambda"
  }
  command = apply
  assert {
    condition     = output.function_name == "int-lambda"
    error_message = "function_name should match input var.name."
  }
  assert {
    condition     = can(regex("^arn:aws:lambda:", output.function_arn))
    error_message = "function_arn should be a Lambda ARN."
  }
}

run "apply_creates_log_group" {
  module {
    source = "./modules/lambda"
  }
  command = apply
  assert {
    condition     = output.log_group_name == "/aws/lambda/int-lambda"
    error_message = "log group should be /aws/lambda/<name>."
  }
}

run "apply_with_env_vars" {
  module {
    source = "./modules/lambda"
  }
  command = apply
  variables {
    name        = "int-lambda-env"
    environment = "staging"
    environment_variables = {
      FOO = "bar"
      BAZ = "qux"
    }
  }
  assert {
    condition     = output.function_name == "int-lambda-env"
    error_message = "Function should apply cleanly with env vars."
  }
}

run "apply_with_vpc_config" {
  module {
    source = "./modules/vpc"
  }
  command = apply
  variables {
    name        = "int-lambda-net"
    environment = "staging"
  }
}

run "apply_lambda_in_vpc" {
  module {
    source = "./modules/lambda"
  }
  command = apply
  variables {
    name               = "int-lambda-vpc"
    environment        = "staging"
    subnet_ids         = run.apply_with_vpc_config.private_subnet_ids
    security_group_ids = []
  }
  assert {
    condition     = can(regex("^arn:aws:lambda:", output.function_arn))
    error_message = "VPC-attached function should apply cleanly."
  }
}
