# RDS MySQL (Multi-AZ, 자동 백업 7일, 암호화)
# 비밀번호는 ephemeral(임시) 값으로 생성 → write-only 인자로만 전달 → state 파일·Git 어디에도 저장 안 됨
ephemeral "random_password" "db" {
  length  = 32
  special = false
}

resource "aws_security_group" "rds" {
  name        = "${local.name}-rds"
  description = "MySQL from EKS only"
  vpc_id      = module.vpc.vpc_id
}

resource "aws_vpc_security_group_ingress_rule" "rds_from_eks" {
  security_group_id            = aws_security_group.rds.id
  referenced_security_group_id = module.eks.cluster_primary_security_group_id
  ip_protocol                  = "tcp"
  from_port                    = 3306
  to_port                      = 3306
  description                  = "EKS Auto Mode nodes"
}

resource "aws_db_instance" "main" {
  identifier     = "${local.name}-mysql"
  engine         = "mysql"
  engine_version = "8.0"
  instance_class = var.db_instance_class

  allocated_storage     = 20
  max_allocated_storage = 100
  storage_type          = "gp3"
  storage_encrypted     = true

  db_name             = "boarddb"
  username            = "board_admin"
  password_wo         = ephemeral.random_password.db.result
  password_wo_version = var.db_password_version

  multi_az               = var.db_multi_az
  db_subnet_group_name   = module.vpc.database_subnet_group_name
  vpc_security_group_ids = [aws_security_group.rds.id]
  publicly_accessible    = false

  backup_retention_period    = 7
  backup_window              = "18:00-19:00" # KST 03:00~04:00
  maintenance_window         = "sun:19:00-sun:20:00"
  auto_minor_version_upgrade = true
  copy_tags_to_snapshot      = true

  deletion_protection       = var.db_deletion_protection
  skip_final_snapshot       = false
  final_snapshot_identifier = "${local.name}-mysql-final"

  enabled_cloudwatch_logs_exports = ["error", "slowquery"]
}
