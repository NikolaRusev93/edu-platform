# Task 2, part 1: a database login just for the users API Lambda.
#
# edu_api logs in with IAM tokens (like edu_iam_user) but can only read and
# write rows in app.users. It cannot create or drop tables.

locals {
  api_db_user = "edu_api"
}

resource "postgresql_role" "api_user" {
  name  = local.api_db_user
  login = true
  roles = ["rds_iam"]
}

resource "postgresql_grant" "api_user_connect" {
  database    = aws_db_instance.postgres.db_name
  role        = postgresql_role.api_user.name
  object_type = "database"
  privileges  = ["CONNECT"]
}

# The table belongs to edu_iam_user (it was created by that login in step 7),
# so the grants on it are run as edu_iam_user too, the same way as the table SQL.
resource "terraform_data" "api_user_grants" {
  triggers_replace = {
    sql   = filesha256("${path.module}/../sql/002_grant_api_user.sql")
    role  = postgresql_role.api_user.id
    table = terraform_data.users_table.id
  }

  provisioner "local-exec" {
    interpreter = ["PowerShell", "-NoProfile", "-ExecutionPolicy", "Bypass", "-File"]
    command     = "${path.module}/../scripts/run-sql.ps1"
    environment = {
      DB_HOST  = aws_db_instance.postgres.address
      SQL_FILE = abspath("${path.module}/../sql/002_grant_api_user.sql")
    }
  }

  depends_on = [postgresql_grant.api_user_connect]
}
