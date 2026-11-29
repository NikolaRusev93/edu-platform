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

# Step 7: the "app" schema, owned by the IAM login so it can create tables in it.
resource "postgresql_schema" "app" {
  name         = "app"
  owner        = postgresql_role.iam_user.name
  drop_cascade = true # destroying the schema also drops its tables

  depends_on = [postgresql_grant.iam_user_connect]
}

# The PostgreSQL provider has no table resource, so Terraform runs a SQL file
# with psql, logged in as edu_iam_user with an IAM token (steps 5-6).
# It re-runs whenever the SQL file changes; the SQL itself is idempotent.
resource "terraform_data" "users_table" {
  triggers_replace = {
    sql    = filesha256("${path.module}/../sql/001_create_users.sql")
    schema = postgresql_schema.app.id
  }

  provisioner "local-exec" {
    interpreter = ["PowerShell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File"]
    command     = "${path.module}/../scripts/run-sql.ps1"
    # Arguments go via environment so the endpoint never needs quoting.
    environment = {
      DB_HOST  = aws_db_instance.postgres.address
      SQL_FILE = abspath("${path.module}/../sql/001_create_users.sql")
    }
  }
}
