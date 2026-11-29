# Task 3: Relational database - RDS for PostgreSQL on a free-tier-eligible instance.
#
# (Aurora was the first choice, but AWS Free plan accounts can't create Aurora
# clusters through the standard API that Terraform uses.)
#
# The subnet group already uses the PUBLIC subnets, because moving an RDS
# instance to a different subnet group later means rebuilding it. The database
# is NOT reachable from the internet yet: publicly_accessible = false and the
# security group allows no inbound traffic. Task 4 flips both.

resource "aws_db_subnet_group" "db" {
  name        = "${local.name}-db"
  description = "Public subnets for the ${local.name} PostgreSQL database"
  subnet_ids  = module.vpc.public_subnets
}

resource "aws_security_group" "db" {
  name        = "${local.name}-db"
  description = "Access to the ${local.name} PostgreSQL database"
  vpc_id      = module.vpc.vpc_id
  # No ingress rules yet. Task 4 adds one for your own IP on port 5432.
}

resource "aws_vpc_security_group_egress_rule" "db_all" {
  security_group_id = aws_security_group.db.id
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_db_instance" "postgres" {
  identifier     = "${local.name}-postgres"
  engine         = "postgres"
  engine_version = var.postgres_engine_version
  instance_class = var.db_instance_class
  db_name        = "edu"

  # Free tier: 20 GB of General Purpose SSD.
  allocated_storage     = 20
  max_allocated_storage = 0 # no storage autoscaling beyond the free 20 GB
  storage_type          = "gp2"
  storage_encrypted     = true

  username = "edu_admin"
  # AWS generates the master password and keeps it in Secrets Manager,
  # so it never appears in Terraform code or state.
  manage_master_user_password = true

  db_subnet_group_name   = aws_db_subnet_group.db.name
  vpc_security_group_ids = [aws_security_group.db.id]
  publicly_accessible    = false # task 4 turns this on
  multi_az               = false

  # Test settings: easy to tear down, minimal backups.
  backup_retention_period      = 1
  skip_final_snapshot          = true
  deletion_protection          = false
  apply_immediately            = true
  performance_insights_enabled = false
  auto_minor_version_upgrade   = true
}
