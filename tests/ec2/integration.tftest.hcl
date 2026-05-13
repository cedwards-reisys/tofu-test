variables {
  name        = "int-ec2"
  environment = "staging"
}

# Stand up a VPC first so the EC2 module has real subnet / vpc ids to use.
run "setup_vpc" {
  module {
    source = "./modules/vpc"
  }
  command = apply
  variables {
    name        = "int-ec2-net"
    environment = "staging"
  }
}

run "apply_single_instance" {
  module {
    source = "./modules/ec2"
  }
  command = apply
  variables {
    name           = "int-ec2"
    environment    = "staging"
    vpc_id         = run.setup_vpc.vpc_id
    subnet_ids     = run.setup_vpc.private_subnet_ids
    instance_count = 1
  }
  assert {
    condition     = length(output.instance_ids) == 1
    error_message = "Expected one instance."
  }
  assert {
    condition     = alltrue([for id in output.instance_ids : can(regex("^i-", id))])
    error_message = "Instance ids should look like i-*."
  }
  assert {
    condition     = can(regex("^sg-", output.security_group_id))
    error_message = "Security group id should look like sg-*."
  }
}

run "apply_three_instances" {
  module {
    source = "./modules/ec2"
  }
  command = apply
  variables {
    name           = "int-ec2-3"
    environment    = "staging"
    vpc_id         = run.setup_vpc.vpc_id
    subnet_ids     = run.setup_vpc.private_subnet_ids
    instance_count = 3
  }
  assert {
    condition     = length(output.instance_ids) == 3
    error_message = "Expected three instances."
  }
}

run "apply_with_ingress_rule" {
  module {
    source = "./modules/ec2"
  }
  command = apply
  variables {
    name        = "int-ec2-ingress"
    environment = "staging"
    vpc_id      = run.setup_vpc.vpc_id
    subnet_ids  = run.setup_vpc.private_subnet_ids
    ingress_rules = {
      https = {
        description = "HTTPS from VPC"
        protocol    = "tcp"
        from_port   = 443
        to_port     = 443
        cidr        = "10.0.0.0/16"
      }
    }
  }
  assert {
    condition     = can(regex("^sg-", output.security_group_id))
    error_message = "SG should still be created with ingress rules."
  }
}
