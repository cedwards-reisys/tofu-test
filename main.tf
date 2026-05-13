terraform {
  required_version = ">= 1.6.0"
  required_providers {
    aws     = { source = "hashicorp/aws", version = "~> 5.70" }
    archive = { source = "hashicorp/archive", version = "~> 2.4" }
    random  = { source = "hashicorp/random", version = "~> 3.6" }
  }
}

# Provider wired to moto_server on localhost:5000.
# skip_* flags bypass AWS preflight calls that moto does not fully emulate.
provider "aws" {
  region                      = var.region
  access_key                  = "test"
  secret_key                  = "test"
  s3_use_path_style           = true
  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_requesting_account_id  = true

  # Every AWS service we might realistically reach should point at moto.
  # Adding a new service module later? Make sure its endpoint is listed here.
  endpoints {
    s3             = var.moto_endpoint
    iam            = var.moto_endpoint
    sts            = var.moto_endpoint
    dynamodb       = var.moto_endpoint
    ec2            = var.moto_endpoint
    kms            = var.moto_endpoint
    cloudwatch     = var.moto_endpoint
    logs           = var.moto_endpoint
    ssm            = var.moto_endpoint
    secretsmanager = var.moto_endpoint
    sns            = var.moto_endpoint
    sqs            = var.moto_endpoint
    lambda         = var.moto_endpoint
    events         = var.moto_endpoint
    apigateway     = var.moto_endpoint
    apigatewayv2   = var.moto_endpoint
    autoscaling    = var.moto_endpoint
    elb            = var.moto_endpoint
    elbv2          = var.moto_endpoint
    rds            = var.moto_endpoint
    route53        = var.moto_endpoint
    ecr            = var.moto_endpoint
    ecs            = var.moto_endpoint
    eks            = var.moto_endpoint
    stepfunctions  = var.moto_endpoint
    kinesis        = var.moto_endpoint
    firehose       = var.moto_endpoint
  }
}

module "stack" {
  source      = "./modules/full-stack"
  name        = var.name
  environment = var.environment
  region      = var.region
  tags        = var.tags
}
