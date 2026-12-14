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

# Its grants on app.users are a Flyway migration (db/migrations/V2__grant_api_user.sql).
