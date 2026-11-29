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

variable "postgres_engine_version" {
  description = "RDS for PostgreSQL engine version."
  type        = string
  default     = "17.9"
}

variable "db_instance_class" {
  description = "RDS instance size. db.t4g.micro is free-tier eligible."
  type        = string
  default     = "db.t4g.micro"
}
