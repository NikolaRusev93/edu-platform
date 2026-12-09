# Task 2, part 3: public REST API in front of the users Lambda.
#
#   POST   /v1/users        create                 body checked against CreateUser
#   GET    /v1/users/{id}   read
#   PUT    /v1/users/{id}   edit (only fields sent) body checked against UpdateUser
#   DELETE /v1/users/{id}   delete
#
# Task 3: this is a REST API (API Gateway v1) rather than an HTTP API, because
# only REST APIs can validate request bodies. A body that doesn't match the
# JSON schema gets a 400 from API Gateway and never reaches the Lambda.
# The Lambda still runs its own checks too (trimming, the {id} format, and
# requests sent without Content-Type: application/json, which API Gateway
# doesn't validate).
#
# There is no login on these routes yet: anyone with the URL can call them.
# Throttling below caps how hard that can hit the database.

resource "aws_api_gateway_rest_api" "main" {
  name        = "${local.name}-api"
  description = "Educational app API"

  endpoint_configuration {
    types = ["REGIONAL"]
  }
}

# --- Request validation -------------------------------------------------------

locals {
  # JSON Schema draft 4, the version API Gateway supports.
  # Keep these rules in step with validateUser in services/users-api/src/handler.mjs.
  user_properties = {
    email = {
      type      = "string"
      maxLength = 254
      pattern   = "^[^\\s@]+@[^\\s@]+\\.[^\\s@]+$"
    }
    fullName = {
      type      = "string"
      minLength = 1
      maxLength = 200
      pattern   = "\\S" # not only spaces
    }
    role = {
      type = "string"
      enum = ["student", "teacher", "admin"]
    }
  }
}

resource "aws_api_gateway_model" "create_user" {
  rest_api_id  = aws_api_gateway_rest_api.main.id
  name         = "CreateUser"
  description  = "Body of POST /v1/users"
  content_type = "application/json"
  schema = jsonencode({
    "$schema"            = "http://json-schema.org/draft-04/schema#"
    title                = "CreateUser"
    type                 = "object"
    required             = ["email", "fullName"]
    properties           = local.user_properties
    additionalProperties = false
  })
}

resource "aws_api_gateway_model" "update_user" {
  rest_api_id  = aws_api_gateway_rest_api.main.id
  name         = "UpdateUser"
  description  = "Body of PUT /v1/users/{id}: at least one field"
  content_type = "application/json"
  schema = jsonencode({
    "$schema"            = "http://json-schema.org/draft-04/schema#"
    title                = "UpdateUser"
    type                 = "object"
    minProperties        = 1
    properties           = local.user_properties
    additionalProperties = false
  })
}

resource "aws_api_gateway_request_validator" "body_and_params" {
  rest_api_id                 = aws_api_gateway_rest_api.main.id
  name                        = "body-and-params"
  validate_request_body       = true
  validate_request_parameters = true
}

# API Gateway's own 400 for a body that fails the schema. The exact reason is
# in the access log (validationError). It can't go in this body safely: AWS
# doesn't escape the quotes in it, which would make the JSON invalid.
resource "aws_api_gateway_gateway_response" "bad_request_body" {
  rest_api_id   = aws_api_gateway_rest_api.main.id
  response_type = "BAD_REQUEST_BODY"
  status_code   = "400"
  response_templates = {
    "application/json" = jsonencode({
      message   = "Invalid request body. Check the users API rules in README.md."
      requestId = "$context.requestId"
    })
  }
}

# --- Routes ------------------------------------------------------------------

resource "aws_api_gateway_resource" "v1" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  parent_id   = aws_api_gateway_rest_api.main.root_resource_id
  path_part   = "v1"
}

resource "aws_api_gateway_resource" "users" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  parent_id   = aws_api_gateway_resource.v1.id
  path_part   = "users"
}

resource "aws_api_gateway_resource" "user" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  parent_id   = aws_api_gateway_resource.users.id
  path_part   = "{id}"
}

locals {
  users_methods = {
    create = { resource_id = aws_api_gateway_resource.users.id, method = "POST", model = aws_api_gateway_model.create_user.name, has_id = false }
    read   = { resource_id = aws_api_gateway_resource.user.id, method = "GET", model = null, has_id = true }
    update = { resource_id = aws_api_gateway_resource.user.id, method = "PUT", model = aws_api_gateway_model.update_user.name, has_id = true }
    delete = { resource_id = aws_api_gateway_resource.user.id, method = "DELETE", model = null, has_id = true }
  }
}

resource "aws_api_gateway_method" "users" {
  for_each = local.users_methods

  rest_api_id          = aws_api_gateway_rest_api.main.id
  resource_id          = each.value.resource_id
  http_method          = each.value.method
  authorization        = "NONE"
  request_validator_id = aws_api_gateway_request_validator.body_and_params.id
  request_models       = each.value.model == null ? null : { "application/json" = each.value.model }
  request_parameters   = each.value.has_id ? { "method.request.path.id" = true } : null
}

resource "aws_api_gateway_integration" "users" {
  for_each = local.users_methods

  rest_api_id             = aws_api_gateway_rest_api.main.id
  resource_id             = each.value.resource_id
  http_method             = aws_api_gateway_method.users[each.key].http_method
  type                    = "AWS_PROXY"
  integration_http_method = "POST" # Lambda is always invoked with POST
  uri                     = aws_lambda_function.users_api.invoke_arn
  timeout_milliseconds    = 12000 # a little longer than the Lambda timeout
}

# --- Deployment and stage ----------------------------------------------------

resource "aws_api_gateway_deployment" "main" {
  rest_api_id = aws_api_gateway_rest_api.main.id

  # A REST API only changes when it is redeployed: redeploy whenever any of
  # these change.
  triggers = {
    redeploy = sha1(jsonencode([
      aws_api_gateway_resource.v1,
      aws_api_gateway_resource.users,
      aws_api_gateway_resource.user,
      aws_api_gateway_model.create_user,
      aws_api_gateway_model.update_user,
      aws_api_gateway_request_validator.body_and_params,
      aws_api_gateway_gateway_response.bad_request_body,
      aws_api_gateway_method.users,
      aws_api_gateway_integration.users,
    ]))
  }

  lifecycle {
    create_before_destroy = true
  }
}

# REST APIs need a per-region IAM role in the account to write any logs.
data "aws_iam_policy_document" "apigw_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["apigateway.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "apigw_cloudwatch" {
  name               = "${local.name}-apigw-cloudwatch"
  assume_role_policy = data.aws_iam_policy_document.apigw_assume.json
}

resource "aws_iam_role_policy_attachment" "apigw_cloudwatch" {
  role       = aws_iam_role.apigw_cloudwatch.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonAPIGatewayPushToCloudWatchLogs"
}

resource "aws_api_gateway_account" "main" {
  cloudwatch_role_arn = aws_iam_role.apigw_cloudwatch.arn
  depends_on          = [aws_iam_role_policy_attachment.apigw_cloudwatch]
}

resource "aws_cloudwatch_log_group" "api_access" {
  name              = "/aws/apigateway/${local.name}-api"
  retention_in_days = 14
}

resource "aws_api_gateway_stage" "main" {
  rest_api_id   = aws_api_gateway_rest_api.main.id
  deployment_id = aws_api_gateway_deployment.main.id
  stage_name    = var.environment

  access_log_settings {
    destination_arn = aws_cloudwatch_log_group.api_access.arn
    format = jsonencode({
      requestId       = "$context.requestId"
      ip              = "$context.identity.sourceIp"
      requestTime     = "$context.requestTime"
      method          = "$context.httpMethod"
      path            = "$context.resourcePath"
      status          = "$context.status"
      latencyMs       = "$context.responseLatency"
      validationError = "$context.error.validationErrorString"
      error           = "$context.integrationErrorMessage"
    })
  }

  depends_on = [aws_api_gateway_account.main]
}

resource "aws_api_gateway_method_settings" "all" {
  rest_api_id = aws_api_gateway_rest_api.main.id
  stage_name  = aws_api_gateway_stage.main.stage_name
  method_path = "*/*"

  settings {
    throttling_rate_limit  = 10 # requests per second, steady
    throttling_burst_limit = 20
  }
}

# Let this API invoke the function.
resource "aws_lambda_permission" "api_invoke_users" {
  statement_id  = "AllowApiGatewayInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.users_api.function_name
  principal     = "apigateway.amazonaws.com"
  source_arn    = "${aws_api_gateway_rest_api.main.execution_arn}/*/*"
}

output "api_url" {
  description = "Base URL of the API, including the stage. Users live at <api_url>/v1/users."
  value       = aws_api_gateway_stage.main.invoke_url
}

output "users_api_function_name" {
  description = "Lambda function behind /v1/users (for logs: aws logs tail /aws/lambda/<name>)."
  value       = aws_lambda_function.users_api.function_name
}
