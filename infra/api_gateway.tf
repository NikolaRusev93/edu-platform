# Task 2, part 3: public HTTP API in front of the users Lambda.
#
#   POST   /v1/users        create
#   GET    /v1/users/{id}   read
#   PUT    /v1/users/{id}   edit (send only the fields to change)
#   DELETE /v1/users/{id}   delete
#
# There is no login on these routes yet: anyone with the URL can call them.
# Throttling below caps how hard that can hit the database.

resource "aws_apigatewayv2_api" "main" {
  name          = "${local.name}-api"
  description   = "Educational app API"
  protocol_type = "HTTP"
}

resource "aws_apigatewayv2_integration" "users_api" {
  api_id                 = aws_apigatewayv2_api.main.id
  integration_type       = "AWS_PROXY"
  integration_uri        = aws_lambda_function.users_api.invoke_arn
  payload_format_version = "2.0"
  timeout_milliseconds   = 12000 # a little longer than the Lambda timeout
}

locals {
  users_routes = toset([
    "POST /v1/users",
    "GET /v1/users/{id}",
    "PUT /v1/users/{id}",
    "DELETE /v1/users/{id}",
  ])
}

resource "aws_apigatewayv2_route" "users" {
  for_each = local.users_routes

  api_id    = aws_apigatewayv2_api.main.id
  route_key = each.value
  target    = "integrations/${aws_apigatewayv2_integration.users_api.id}"
}

resource "aws_cloudwatch_log_group" "api_access" {
  name              = "/aws/apigateway/${local.name}-api"
  retention_in_days = 14
}

resource "aws_apigatewayv2_stage" "default" {
  api_id      = aws_apigatewayv2_api.main.id
  name        = "$default"
  auto_deploy = true

  default_route_settings {
    throttling_rate_limit  = 10 # requests per second, steady
    throttling_burst_limit = 20
  }

  access_log_settings {
    destination_arn = aws_cloudwatch_log_group.api_access.arn
    format = jsonencode({
      requestId   = "$context.requestId"
      ip          = "$context.identity.sourceIp"
      requestTime = "$context.requestTime"
      routeKey    = "$context.routeKey"
      status      = "$context.status"
      latencyMs   = "$context.responseLatency"
      error       = "$context.integrationErrorMessage"
    })
  }
}

# Let this API invoke the function.
resource "aws_lambda_permission" "api_invoke_users" {
  statement_id  = "AllowApiGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.users_api.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_apigatewayv2_api.main.execution_arn}/*/*"
}

output "api_url" {
  description = "Base URL of the HTTP API. Users live at <api_url>/v1/users."
  value       = aws_apigatewayv2_stage.default.invoke_url
}

output "users_api_function_name" {
  description = "Lambda function behind /v1/users (for logs: aws logs tail /aws/lambda/<name>)."
  value       = aws_lambda_function.users_api.function_name
}
