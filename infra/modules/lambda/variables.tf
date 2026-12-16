variable "name" {
  description = "Prefix for resource names."
  type        = string
}

variable "aws_region" {
  description = "AWS region of the database."
  type        = string
}

variable "account_id" {
  description = "AWS account of the database."
  type        = string
}

variable "subnet_ids" {
  description = "Private subnets the function runs in."
  type        = list(string)
}

variable "security_group_id" {
  description = "Security group that may reach the database."
  type        = string
}

variable "database" {
  description = "Where the database is and which user to log in as (with an IAM token)."
  type = object({
    host        = string
    port        = number
    name        = string
    resource_id = string
    user        = string
  })
}
