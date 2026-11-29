# Steps 6-7: manage objects INSIDE PostgreSQL with the cyrilgdn/postgresql provider.
#
# Terraform logs in as the master user, whose password AWS generated and keeps
# in Secrets Manager (step 3). Note: the password is read into Terraform state,
# which stays on your machine (terraform.tfstate is gitignored).

data "aws_secretsmanager_secret_version" "db_master" {
  secret_id = aws_db_instance.postgres.master_user_secret[0].secret_arn
}

provider "postgresql" {
  host            = aws_db_instance.postgres.address
  port            = aws_db_instance.postgres.port
  database        = aws_db_instance.postgres.db_name
  username        = aws_db_instance.postgres.username
  password        = jsondecode(data.aws_secretsmanager_secret_version.db_master.secret_string)["password"]
  sslmode         = "require"
  superuser       = false # the RDS master user is not a true superuser
  connect_timeout = 15
}

# Step 6: the database login used with IAM tokens instead of a password.
# Membership in the built-in rds_iam role is what turns on IAM auth for it.
resource "postgresql_role" "iam_user" {
  name  = local.db_iam_user
  login = true
  roles = ["rds_iam"]
}

resource "postgresql_grant" "iam_user_connect" {
  database    = aws_db_instance.postgres.db_name
  role        = postgresql_role.iam_user.name
  object_type = "database"
  privileges  = ["CONNECT"]
}
