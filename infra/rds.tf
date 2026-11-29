# Task 3: Aurora Serverless v2 (PostgreSQL) with cheap test settings.
#
# The subnet group already uses the PUBLIC subnets, because changing an Aurora
# cluster's subnet group later forces a full replacement. The database is NOT
# reachable from the internet yet: the instance has publicly_accessible = false
# and the security group allows no inbound traffic. Task 4 flips both.

resource "aws_db_subnet_group" "aurora" {
  name        = "${local.name}-aurora"
  description = "Public subnets for the ${local.name} Aurora cluster"
  subnet_ids  = module.vpc.public_subnets
}

resource "aws_security_group" "aurora" {
  name        = "${local.name}-aurora"
  description = "Access to the ${local.name} Aurora cluster"
  vpc_id      = module.vpc.vpc_id
  # No ingress rules yet. Task 4 adds one for your own IP on port 5432.
}

resource "aws_vpc_security_group_egress_rule" "aurora_all" {
  security_group_id = aws_security_group.aurora.id
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_rds_cluster" "aurora" {
  cluster_identifier = "${local.name}-aurora"
  engine             = "aurora-postgresql"
  engine_mode        = "provisioned" # Serverless v2 runs on the provisioned engine mode
  engine_version     = var.aurora_engine_version
  database_name      = "edu"

  master_username = "edu_admin"
  # AWS generates the master password and keeps it in Secrets Manager,
  # so it never appears in Terraform code or state.
  manage_master_user_password = true

  db_subnet_group_name   = aws_db_subnet_group.aurora.name
  vpc_security_group_ids = [aws_security_group.aurora.id]

  serverlessv2_scaling_configuration {
    min_capacity             = 0 # pauses to zero compute when idle
    max_capacity             = var.aurora_max_acu
    seconds_until_auto_pause = 300
  }

  storage_encrypted = true

  # Test settings: easy to tear down, minimal backups.
  backup_retention_period = 1
  skip_final_snapshot     = true
  deletion_protection     = false
  apply_immediately       = true
}

resource "aws_rds_cluster_instance" "aurora" {
  identifier          = "${local.name}-aurora-1"
  cluster_identifier  = aws_rds_cluster.aurora.id
  engine              = aws_rds_cluster.aurora.engine
  engine_version      = aws_rds_cluster.aurora.engine_version
  instance_class      = "db.serverless"
  publicly_accessible = false # task 4 turns this on

  performance_insights_enabled = false
  apply_immediately            = true
}
