# Network path from the users API Lambda to the database. Both security groups
# live here because each one's rule points at the other; the Lambda module only
# gets the ID of the group to attach.

resource "aws_security_group" "users_api" {
  name        = "${var.name}-users-api"
  description = "Users API Lambda: outbound to PostgreSQL only"
  vpc_id      = var.vpc_id
}

resource "aws_vpc_security_group_egress_rule" "users_api_to_db" {
  security_group_id            = aws_security_group.users_api.id
  description                  = "PostgreSQL"
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  referenced_security_group_id = aws_security_group.db.id
}

resource "aws_vpc_security_group_ingress_rule" "db_from_users_api" {
  security_group_id            = aws_security_group.db.id
  description                  = "PostgreSQL from the users API Lambda"
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  referenced_security_group_id = aws_security_group.users_api.id
}
