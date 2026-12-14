variable "name" {
  description = "Prefix for resource names."
  type        = string
}

variable "stage_name" {
  description = "Stage to deploy to. It is the last part of the API URL, e.g. dev."
  type        = string
}

variable "users_lambda" {
  description = "Lambda function behind /v1/users."
  type = object({
    function_name = string
    invoke_arn    = string
  })
}
