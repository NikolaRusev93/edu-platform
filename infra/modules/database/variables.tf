variable "name" {
  description = "Prefix for resource names."
  type        = string
}

variable "aws_region" {
  description = "AWS region, for IAM policies and Flyway's login token."
  type        = string
}

variable "aws_profile" {
  description = "AWS CLI profile Flyway's login token is made with."
  type        = string
}

variable "account_id" {
  description = "AWS account ID, for IAM policies."
  type        = string
}

variable "vpc_id" {
  description = "VPC the database is in."
  type        = string
}

variable "subnet_ids" {
  description = "Public subnets for the database."
  type        = list(string)
}

variable "allowed_cidrs" {
  description = "IP ranges allowed to reach PostgreSQL on port 5432."
  type        = list(string)
}

variable "engine_version" {
  description = "RDS for PostgreSQL engine version."
  type        = string
}

variable "instance_class" {
  description = "RDS instance size."
  type        = string
}

variable "iam_principal_user" {
  description = "IAM user allowed to log in to PostgreSQL with IAM tokens."
  type        = string
}
