# Network for the app: one VPC across 3 availability zones.
# Public subnets route to the internet gateway (the database goes here in step 4).
# Private subnets have no internet route. NAT gateways are off because they
# cost ~$35/month each and nothing here needs outbound internet from private subnets yet.

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.0"

  name = var.name
  cidr = var.vpc_cidr

  azs             = local.azs
  public_subnets  = [for i, _ in local.azs : cidrsubnet(var.vpc_cidr, 8, i)]
  private_subnets = [for i, _ in local.azs : cidrsubnet(var.vpc_cidr, 8, i + 10)]

  enable_nat_gateway = false

  # Required for a publicly reachable RDS endpoint to resolve to a public IP.
  enable_dns_hostnames = true
  enable_dns_support   = true

  map_public_ip_on_launch = false
}

data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  azs = slice(data.aws_availability_zones.available.names, 0, 3)
}
