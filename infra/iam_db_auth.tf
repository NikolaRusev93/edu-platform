# Step 5: IAM database authentication.
#
# With IAM auth on, a PostgreSQL user that has the rds_iam role logs in with a
# short-lived token (valid 15 minutes) from `aws rds generate-db-auth-token`
# instead of a password. This policy says which IAM identity may get tokens
# for which database user.

locals {
  db_iam_user = "edu_iam_user" # PostgreSQL user that logs in with IAM (created in step 6)
}

data "aws_iam_policy_document" "db_connect" {
  statement {
    sid     = "ConnectAsIamDbUser"
    actions = ["rds-db:connect"]
    resources = [
      "arn:aws:rds-db:${var.aws_region}:${data.aws_caller_identity.current.account_id}:dbuser:${aws_db_instance.postgres.resource_id}/${local.db_iam_user}"
    ]
  }
}

resource "aws_iam_policy" "db_connect" {
  name        = "${local.name}-db-connect"
  description = "Allow IAM authentication to ${aws_db_instance.postgres.identifier} as ${local.db_iam_user}"
  policy      = data.aws_iam_policy_document.db_connect.json
}

resource "aws_iam_user_policy_attachment" "db_connect" {
  user       = var.db_iam_principal_user
  policy_arn = aws_iam_policy.db_connect.arn
}
