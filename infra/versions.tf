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
