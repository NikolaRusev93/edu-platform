# Tables, indexes and grants inside the database are Flyway migrations in
# migrations/ (V1__..., V2__...). Terraform only creates what they need first
# (the app schema and the edu_iam_user / edu_api roles), then runs
# `flyway migrate` as edu_iam_user with an IAM token.
#
# This re-runs whenever a migration file or flyway.toml changes. Flyway
# itself skips migrations that are already applied, so re-running is safe.
# The command is plain `node ...`, so it works the same on Windows, macOS and
# Linux (Terraform runs it with cmd on Windows and /bin/sh elsewhere).

locals {
  db_migration_files = sort(fileset("${path.module}/migrations", "*.sql"))
}

resource "terraform_data" "db_migrations" {
  triggers_replace = {
    migrations = sha256(join("\n", [
      for f in local.db_migration_files : "${f}:${filesha256("${path.module}/migrations/${f}")}"
    ]))
    config   = filesha256("${path.module}/flyway.toml")
    schema   = postgresql_schema.app.id
    api_user = postgresql_role.api_user.id
  }

  provisioner "local-exec" {
    working_dir = "${path.module}/../../.." # repo root
    command     = "node scripts/flyway.mjs migrate"
    environment = {
      DB_HOST     = aws_db_instance.postgres.address
      DB_PORT     = tostring(aws_db_instance.postgres.port)
      AWS_PROFILE = var.aws_profile
      AWS_REGION  = var.aws_region
    }
  }

  depends_on = [postgresql_grant.api_user_connect]
}
