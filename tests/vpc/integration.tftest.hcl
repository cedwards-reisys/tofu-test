variables {
  name        = "int-vpc"
  environment = "staging"
}

run "apply_creates_vpc" {
  module {
    source = "./modules/vpc"
  }
  command = apply

  assert {
    condition     = can(regex("^vpc-", output.vpc_id))
    error_message = "vpc_id should look like vpc-*."
  }
  assert {
    condition     = output.vpc_cidr == "10.0.0.0/16"
    error_message = "VPC CIDR should match the default."
  }
}

run "apply_creates_subnets" {
  module {
    source = "./modules/vpc"
  }
  command = apply

  assert {
    condition     = length(output.public_subnet_ids) == 2
    error_message = "Expected 2 public subnets."
  }
  assert {
    condition     = alltrue([for id in output.public_subnet_ids : can(regex("^subnet-", id))])
    error_message = "Public subnet IDs should look like subnet-*."
  }
}

run "apply_creates_igw" {
  module {
    source = "./modules/vpc"
  }
  command = apply

  assert {
    condition     = can(regex("^igw-", output.internet_gateway_id))
    error_message = "IGW id should look like igw-*."
  }
}

run "apply_creates_flow_log_group" {
  module {
    source = "./modules/vpc"
  }
  command = apply

  assert {
    condition     = startswith(output.flow_log_group_name, "/aws/vpc/")
    error_message = "Flow log group should live under /aws/vpc/."
  }
}
