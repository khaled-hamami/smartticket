# RDS MySQL is created in private data subnets and never receives a public IP.
# AWS account ID is used only to make the RDS secret name account-specific.
data "aws_caller_identity" "current" {}

resource "aws_db_subnet_group" "main" {
  count = var.enable_database ? 1 : 0

  name       = "${var.name}-db-subnet-group"
  subnet_ids = aws_subnet.data[*].id

  tags = {
    Name = "${var.name}-db-subnet-group"
  }
}

resource "random_password" "db" {
  count = var.enable_database ? 1 : 0

  length           = 20
  special          = true
  override_special = "!#$%&*()-_=+[]{}<>:?"
}

resource "aws_secretsmanager_secret" "db" {
  count = var.enable_database ? 1 : 0

  name                    = "${var.name}-rds-${data.aws_caller_identity.current.account_id}"
  recovery_window_in_days = 0

  tags = {
    Name = "${var.name}-rds-secret"
  }
}

resource "aws_secretsmanager_secret_version" "db" {
  count = var.enable_database ? 1 : 0

  secret_id = aws_secretsmanager_secret.db[0].id
  secret_string = jsonencode({
    username = var.db_username
    password = random_password.db[0].result
  })
}

resource "random_password" "app_jwt" {
  length  = 48
  special = false
}

resource "aws_secretsmanager_secret" "app_jwt" {
  name                    = "${var.name}-app-jwt"
  recovery_window_in_days = 0

  tags = {
    Name = "${var.name}-app-jwt"
  }
}

resource "aws_secretsmanager_secret_version" "app_jwt" {
  secret_id     = aws_secretsmanager_secret.app_jwt.id
  secret_string = random_password.app_jwt.result
}

resource "aws_db_instance" "main" {
  count = var.enable_database ? 1 : 0

  identifier              = "${var.name}-mysql"
  engine                  = "mysql"
  engine_version          = "8.0"
  instance_class          = "db.t3.micro"
  allocated_storage       = 20
  storage_type            = "gp3"
  storage_encrypted       = true
  multi_az                = var.rds_multi_az
  db_name                 = var.db_name
  username                = var.db_username
  password                = random_password.db[0].result
  port                    = 3306
  db_subnet_group_name    = aws_db_subnet_group.main[0].name
  vpc_security_group_ids  = [aws_security_group.db.id]
  publicly_accessible     = false
  backup_retention_period = 7
  backup_window           = "03:00-04:00"
  maintenance_window      = "sun:04:00-sun:05:00"
  skip_final_snapshot     = true
  apply_immediately       = true
  deletion_protection     = false

  tags = {
    Name = "${var.name}-mysql"
  }
}
