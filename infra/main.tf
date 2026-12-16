# The whole app, put together from five modules. Each module only knows what is
# passed to it here.

locals {
  name = "${var.project}-${var.environment}"
}

data "aws_caller_identity" "current" {}

# Called "network" rather than "vpc" because the community VPC module used to be
# module.vpc here, and moved.tf has to tell the two apart.
module "network" {
  source = "./modules/vpc"

  name     = local.name
  vpc_cidr = var.vpc_cidr
}

module "database" {
  source = "./modules/database"

  name               = local.name
  aws_region         = var.aws_region
  aws_profile        = var.aws_profile
  account_id         = data.aws_caller_identity.current.account_id
  vpc_id             = module.network.vpc_id
  subnet_ids         = module.network.public_subnet_ids
  allowed_cidrs      = var.db_allowed_cidrs
  engine_version     = var.postgres_engine_version
  instance_class     = var.db_instance_class
  iam_principal_user = var.db_iam_principal_user
}

module "lambda" {
  source = "./modules/lambda"

  name              = local.name
  aws_region        = var.aws_region
  account_id        = data.aws_caller_identity.current.account_id
  subnet_ids        = module.network.private_subnet_ids
  security_group_id = module.database.users_api_security_group_id
  database          = module.database.users_api_connection
}

module "api_gateway_account" {
  source = "./modules/api_gateway_account"

  name = local.name
}

module "api_gateway" {
  source = "./modules/api_gateway"

  name         = local.name
  stage_name   = var.environment
  users_lambda = module.lambda

  # A stage can't write access logs until the account has its CloudWatch role.
  depends_on = [module.api_gateway_account]
}
