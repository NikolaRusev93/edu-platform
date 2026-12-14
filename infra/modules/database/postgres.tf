# Steps 6-7: manage roles and schemas INSIDE PostgreSQL with the cyrilgdn/postgresql provider.
#
# Terraform logs in as the master user, whose password AWS generated and keeps
# in Secrets Manager (step 3). That login is set up in infra/versions.tf:
# Terraform recommends keeping provider blocks out of modules. Note: the password
# is read into Terraform state, which stays on your machine (terraform.tfstate
# is gitignored).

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

# Tables and grants inside the schema are Flyway migrations: see db_migrations.tf.
