# Tables, indexes and grants inside the database are Flyway migrations in
# db/migrations (V1__..., V2__...). Terraform only creates what they need first
# (the app schema and the edu_iam_user / edu_api roles), then runs
# `flyway migrate` as edu_iam_user with an IAM token.
#
# This re-runs whenever a migration file or db/flyway.toml changes. Flyway
# itself skips migrations that are already applied, so re-running is safe.
# The command is plain `node ...`, so it works the same on Windows, macOS and
# Linux (Terraform runs it with cmd on Windows and /bin/sh elsewhere).

locals {
  db_dir             = "${path.module}/../db"
  db_migration_files = sort(fileset("${local.db_dir}/migrations", "*.sql"))
}

resource "terraform_data" "db_migrations" {
  triggers_replace = {
    migrations = sha256(join("\n", [
      for f in local.db_migration_files : "${f}:${filesha256("${local.db_dir}/migrations/${f}")}"
    ]))
    config   = filesha256("${local.db_dir}/flyway.toml")
    schema   = postgresql_schema.app.id
    api_user = postgresql_role.api_user.id
  }

  provisioner "local-exec" {
    working_dir = "${path.module}/.."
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

# These two used to run sql/*.sql through a PowerShell script. Their work is now
# V1 and V2 above. `destroy = false` just forgets them: nothing in the database
# is dropped. These blocks can be deleted once every copy of the state has
# been applied with this version.
removed {
  from = terraform_data.users_table
  lifecycle {
    destroy = false
  }
}

removed {
  from = terraform_data.api_user_grants
  lifecycle {
    destroy = false
  }
}
