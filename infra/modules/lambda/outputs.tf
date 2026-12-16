output "function_name" {
  value = aws_lambda_function.users_api.function_name
}

output "invoke_arn" {
  description = "ARN that API Gateway uses to call the function."
  value       = aws_lambda_function.users_api.invoke_arn
}
