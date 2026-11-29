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

variable "vpc_cidr" {
  description = "IP range for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "aurora_engine_version" {
  description = "Aurora PostgreSQL engine version. Needs 16.3+ or 17.x for scale-to-zero."
  type        = string
  default     = "17.11"
}

variable "aurora_max_acu" {
  description = "Maximum Aurora Serverless v2 capacity units. 1 ACU is about 2 GiB of memory."
  type        = number
  default     = 2
}
