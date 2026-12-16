output "aws_account_id" {
  value = data.aws_caller_identity.current.account_id
}

output "vpc_id" {
  value = module.network.vpc_id
}

output "public_subnet_ids" {
  value = module.network.public_subnet_ids
}

output "private_subnet_ids" {
  value = module.network.private_subnet_ids
}

output "db_endpoint" {
  description = "Hostname of the PostgreSQL database."
  value       = module.database.address
}

output "db_master_secret_arn" {
  description = "Secrets Manager secret holding the generated master password."
  value       = module.database.master_secret_arn
}

output "api_url" {
  description = "Base URL of the API, including the stage. Users live at <api_url>/v1/users."
  value       = module.api_gateway.api_url
}

output "users_api_function_name" {
  description = "Lambda function behind /v1/users (for logs: aws logs tail /aws/lambda/<name>)."
  value       = module.lambda.function_name
}
