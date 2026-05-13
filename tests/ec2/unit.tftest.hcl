variables {
  name        = "unit-ec2"
  environment = "dev"
  vpc_id      = "vpc-unit"
  subnet_ids  = ["subnet-a", "subnet-b"]
}

run "defaults_valid" {
  module {
    source = "./modules/ec2"
  }
  command = plan
  assert {
    condition     = output.tags.ManagedBy == "opentofu"
    error_message = "ManagedBy tag should propagate."
  }
}

run "rejects_disallowed_instance_type" {
  module {
    source = "./modules/ec2"
  }
  command = plan
  variables {
    name          = "unit-ec2"
    environment   = "dev"
    vpc_id        = "vpc-unit"
    subnet_ids    = ["subnet-a"]
    instance_type = "p4d.24xlarge"
  }
  expect_failures = [var.instance_type]
}

run "rejects_out_of_range_instance_count" {
  module {
    source = "./modules/ec2"
  }
  command = plan
  variables {
    name           = "unit-ec2"
    environment    = "dev"
    vpc_id         = "vpc-unit"
    subnet_ids     = ["subnet-a"]
    instance_count = 0
  }
  expect_failures = [var.instance_count]
}

run "rejects_zero_subnets" {
  module {
    source = "./modules/ec2"
  }
  command = plan
  variables {
    name        = "unit-ec2"
    environment = "dev"
    vpc_id      = "vpc-unit"
    subnet_ids  = []
  }
  expect_failures = [var.subnet_ids]
}

run "rejects_tiny_root_volume" {
  module {
    source = "./modules/ec2"
  }
  command = plan
  variables {
    name             = "unit-ec2"
    environment      = "dev"
    vpc_id           = "vpc-unit"
    subnet_ids       = ["subnet-a"]
    root_volume_size = 4
  }
  expect_failures = [var.root_volume_size]
}
