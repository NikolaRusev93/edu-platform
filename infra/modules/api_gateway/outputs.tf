output "api_url" {
  description = "Base URL of the API, including the stage."
  value       = aws_api_gateway_stage.main.invoke_url
}
