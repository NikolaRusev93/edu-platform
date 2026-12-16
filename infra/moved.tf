# Tells Terraform that resources it already created now live inside modules, so
# it renames them in its state instead of destroying and recreating them.
#
# Only resources that had been applied before the split are listed. These blocks
# can be deleted once every copy of the state has been applied with them.

moved {
  from = module.vpc
  to   = module.network.module.vpc
}

moved {
  from = aws_db_subnet_group.db
  to   = module.database.aws_db_subnet_group.db
}

moved {
  from = aws_security_group.db
  to   = module.database.aws_security_group.db
}

moved {
  from = aws_vpc_security_group_ingress_rule.db_postgres
  to   = module.database.aws_vpc_security_group_ingress_rule.db_postgres
}

moved {
  from = aws_vpc_security_group_egress_rule.db_all
  to   = module.database.aws_vpc_security_group_egress_rule.db_all
}

moved {
  from = aws_db_instance.postgres
  to   = module.database.aws_db_instance.postgres
}

moved {
  from = aws_iam_policy.db_connect
  to   = module.database.aws_iam_policy.db_connect
}

moved {
  from = aws_iam_user_policy_attachment.db_connect
  to   = module.database.aws_iam_user_policy_attachment.db_connect
}

moved {
  from = postgresql_role.iam_user
  to   = module.database.postgresql_role.iam_user
}

moved {
  from = postgresql_grant.iam_user_connect
  to   = module.database.postgresql_grant.iam_user_connect
}

moved {
  from = postgresql_schema.app
  to   = module.database.postgresql_schema.app
}

# These two used to run sql/*.sql through a PowerShell script. Their work is now
# the Flyway migrations V1 and V2 in modules/database/migrations.
# `destroy = false` just forgets them: nothing in the database is dropped.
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
