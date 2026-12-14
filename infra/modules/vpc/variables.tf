variable "name" {
  description = "Name of the VPC and prefix for its resources."
  type        = string
}

variable "vpc_cidr" {
  description = "IP range for the VPC."
  type        = string
}
