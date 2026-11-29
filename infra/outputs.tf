output "aws_account_id" {
  value = data.aws_caller_identity.current.account_id
}

output "vpc_id" {
  value = module.vpc.vpc_id
}

output "public_subnet_ids" {
  value = module.vpc.public_subnets
}

output "private_subnet_ids" {
  value = module.vpc.private_subnets
}

output "db_endpoint" {
  description = "Hostname of the PostgreSQL database."
  value       = aws_db_instance.postgres.address
}

output "db_master_secret_arn" {
  description = "Secrets Manager secret holding the generated master password."
  value       = aws_db_instance.postgres.master_user_secret[0].secret_arn
}
