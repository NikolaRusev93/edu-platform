terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    # cyrilgdn/postgresql is not a HashiCorp provider, so every module that uses
    # it has to say where it comes from.
    postgresql = {
      source  = "cyrilgdn/postgresql"
      version = "~> 1.25"
    }
  }
}
