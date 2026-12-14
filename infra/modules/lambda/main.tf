# Task 2, part 2: the Lambda function behind /v1/users.
#
# Network: the function runs in the PRIVATE subnets, so it reaches the database
# over the VPC's own network. Port 5432 stays closed to the internet (only your
# IPs in db_allowed_cidrs); the database security group lets in the Lambda's
# security group instead (both groups are in modules/database). No NAT gateway
# is needed: the IAM token is signed inside the function, and logs go to
# CloudWatch through the Lambda service.
#
# Code: the code/ folder next to this file. Run `npm ci --omit=dev` there before
# `terraform apply` so node_modules is in the zip (the check below insists).

locals {
  code_dir = "${path.module}/code"
}

data "archive_file" "users_api" {
  type        = "zip"
  source_dir  = local.code_dir
  output_path = "${path.root}/.build/users-api.zip"
  excludes    = ["test/**", "package-lock.json"]
}

# --- Permissions --------------------------------------------------------------

data "aws_iam_policy_document" "lambda_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "users_api" {
  name               = "${var.name}-users-api"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume.json
}

# CloudWatch Logs, plus creating the network interfaces a VPC function needs.
resource "aws_iam_role_policy_attachment" "users_api_vpc" {
  role       = aws_iam_role.users_api.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

# Log in to PostgreSQL as edu_api with an IAM token, and only as edu_api.
data "aws_iam_policy_document" "users_api_db_connect" {
  statement {
    actions = ["rds-db:connect"]
    resources = [
      "arn:aws:rds-db:${var.aws_region}:${var.account_id}:dbuser:${var.database.resource_id}/${var.database.user}"
    ]
  }
}

resource "aws_iam_role_policy" "users_api_db_connect" {
  name   = "rds-db-connect"
  role   = aws_iam_role.users_api.id
  policy = data.aws_iam_policy_document.users_api_db_connect.json
}

# --- Function ----------------------------------------------------------------

resource "aws_cloudwatch_log_group" "users_api" {
  name              = "/aws/lambda/${var.name}-users-api"
  retention_in_days = 14
}

resource "aws_lambda_function" "users_api" {
  function_name    = "${var.name}-users-api"
  description      = "Create, read, edit and delete users in app.users"
  role             = aws_iam_role.users_api.arn
  runtime          = "nodejs22.x" //node.js version is too old. Lets use 26
  architectures    = ["arm64"]
  handler          = "src/index.handler"
  filename         = data.archive_file.users_api.output_path
  source_code_hash = data.archive_file.users_api.output_base64sha256
  timeout          = 10
  memory_size      = 256

  vpc_config {
    subnet_ids         = var.subnet_ids
    security_group_ids = [var.security_group_id]
  }

  environment {
    variables = {
      DB_HOST = var.database.host
      DB_PORT = tostring(var.database.port)
      DB_NAME = var.database.name
      DB_USER = var.database.user
    }
  }

  lifecycle {
    precondition {
      condition     = fileexists("${local.code_dir}/node_modules/pg/package.json")
      error_message = "infra/modules/lambda/code/node_modules is missing. Run `npm ci --omit=dev` in infra/modules/lambda/code, then apply again."
    }
  }

  depends_on = [
    aws_cloudwatch_log_group.users_api,
    aws_iam_role_policy_attachment.users_api_vpc,
  ]
}
