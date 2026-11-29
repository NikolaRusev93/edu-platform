variable "aws_region" {
  description = "AWS region to deploy into."
  type        = string
  default     = "eu-north-1"
}

variable "aws_profile" {
  description = "Named AWS CLI profile to use (set up with `aws configure sso` or `aws configure`)."
  type        = string
  default     = "edu-platform"
}

variable "project" {
  description = "Short name used as a prefix for resource names."
  type        = string
  default     = "edu-platform"
}

variable "environment" {
  description = "Deployment environment, e.g. dev or prod."
  type        = string
  default     = "dev"
}
