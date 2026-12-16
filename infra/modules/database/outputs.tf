output "address" {
  description = "Hostname of the database."
  value       = aws_db_instance.postgres.address
}

output "port" {
  value = aws_db_instance.postgres.port
}

output "db_name" {
  value = aws_db_instance.postgres.db_name
}

output "master_username" {
  value = aws_db_instance.postgres.username
}

output "master_secret_arn" {
  description = "Secrets Manager secret holding the generated master password."
  value       = aws_db_instance.postgres.master_user_secret[0].secret_arn
}

output "users_api_security_group_id" {
  description = "Attach this to the users API Lambda so it can reach the database."
  value       = aws_security_group.users_api.id
}

output "users_api_connection" {
  description = "What the users API Lambda needs to connect as edu_api."
  value = {
    host        = aws_db_instance.postgres.address
    port        = aws_db_instance.postgres.port
    name        = aws_db_instance.postgres.db_name
    resource_id = aws_db_instance.postgres.resource_id
    user        = postgresql_role.api_user.name
  }

  # Whatever uses this waits until app.users exists and edu_api may use it.
  depends_on = [terraform_data.db_migrations]
}
