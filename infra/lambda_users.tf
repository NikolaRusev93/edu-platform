# Task 2, part 2: the Lambda function behind /v1/users.
#
# Network: the function runs in the PRIVATE subnets, so it reaches the database
# over the VPC's own network. Port 5432 stays closed to the internet (only your
# IPs in db_allowed_cidrs); the database security group lets in the Lambda's
# security group instead. No NAT gateway is needed: the IAM token is signed
# inside the function, and logs go to CloudWatch through the Lambda service.
#
# Code: services/users-api. Run `npm ci --omit=dev` in that folder before
# `terraform apply` so node_modules is in the zip (the check below insists).

locals {
  users_api_dir = "${path.module}/../services/users-api"
}

data "archive_file" "users_api" {
  type        = "zip"
  source_dir  = local.users_api_dir
  output_path = "${path.module}/.build/users-api.zip"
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
  name               = "${local.name}-users-api"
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
      "arn:aws:rds-db:${var.aws_region}:${data.aws_caller_identity.current.account_id}:dbuser:${aws_db_instance.postgres.resource_id}/${local.api_db_user}"
    ]
  }
}

resource "aws_iam_role_policy" "users_api_db_connect" {
  name   = "rds-db-connect"
  role   = aws_iam_role.users_api.id
  policy = data.aws_iam_policy_document.users_api_db_connect.json
}

# --- Network -----------------------------------------------------------------

# this should be in the db module
resource "aws_security_group" "users_api" {
  name        = "${local.name}-users-api"
  description = "Users API Lambda: outbound to PostgreSQL only"
  vpc_id      = module.vpc.vpc_id
}

resource "aws_vpc_security_group_egress_rule" "users_api_to_db" {
  security_group_id            = aws_security_group.users_api.id
  description                  = "PostgreSQL"
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  referenced_security_group_id = aws_security_group.db.id
}

resource "aws_vpc_security_group_ingress_rule" "db_from_users_api" {
  security_group_id            = aws_security_group.db.id
  description                  = "PostgreSQL from the users API Lambda"
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  referenced_security_group_id = aws_security_group.users_api.id
}

# --- Function ----------------------------------------------------------------

resource "aws_cloudwatch_log_group" "users_api" {
  name              = "/aws/lambda/${local.name}-users-api"
  retention_in_days = 14
}

resource "aws_lambda_function" "users_api" {
  function_name    = "${local.name}-users-api"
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
    subnet_ids         = module.vpc.private_subnets
    security_group_ids = [aws_security_group.users_api.id]
  }

  environment {
    variables = {
      DB_HOST = aws_db_instance.postgres.address
      DB_PORT = tostring(aws_db_instance.postgres.port)
      DB_NAME = aws_db_instance.postgres.db_name
      DB_USER = local.api_db_user
    }
  }

  lifecycle {
    precondition {
      condition     = fileexists("${local.users_api_dir}/node_modules/pg/package.json")
      error_message = "services/users-api/node_modules is missing. Run `npm ci --omit=dev` in services/users-api, then apply again."
    }
  }

  depends_on = [
    aws_cloudwatch_log_group.users_api,
    aws_iam_role_policy_attachment.users_api_vpc,
    terraform_data.db_migrations, # app.users exists and edu_api may use it
  ]
}
