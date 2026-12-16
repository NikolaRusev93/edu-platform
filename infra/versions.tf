terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    postgresql = {
      source  = "cyrilgdn/postgresql"
      version = "~> 1.25"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "~> 2.7"
    }
  }

  # State is kept locally (infra/terraform.tfstate, gitignored) to start.
  # Once things work, move it to S3 by uncommenting this block and running
  # `terraform init -migrate-state`. use_lockfile needs no DynamoDB table.
  #
  # backend "s3" {
  #   bucket       = "<your-state-bucket>"
  #   key          = "edu-platform/terraform.tfstate"
  #   region       = "eu-north-1"
  #   use_lockfile = true
  # }
}

provider "aws" {
  region  = var.aws_region
  profile = var.aws_profile

  default_tags {
    tags = {
      Project     = var.project
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}

# Logs in to PostgreSQL as the master user, so modules/database can create roles
# and schemas in it. AWS generated the password and keeps it in Secrets Manager.
data "aws_secretsmanager_secret_version" "db_master" {
  secret_id = module.database.master_secret_arn
}

provider "postgresql" {
  host            = module.database.address
  port            = module.database.port
  database        = module.database.db_name
  username        = module.database.master_username
  password        = jsondecode(data.aws_secretsmanager_secret_version.db_master.secret_string)["password"]
  sslmode         = "require"
  superuser       = false # the RDS master user is not a true superuser
  connect_timeout = 15
}
