# Secrets Manager — External Secrets가 읽어서 K8s Secret으로 만듦 (deploy/shared/external-secret.yaml)
resource "aws_secretsmanager_secret" "rds_master" {
  name                    = "kkn-board/${var.environment}/rds-master"
  description             = "RDS 계정 (username/password)"
  recovery_window_in_days = 7
}

resource "aws_secretsmanager_secret_version" "rds_master" {
  secret_id = aws_secretsmanager_secret.rds_master.id
  # write-only: 값이 state에 저장되지 않음 (RDS에 넣은 것과 같은 ephemeral 비밀번호)
  secret_string_wo = jsonencode({
    username = aws_db_instance.main.username
    password = ephemeral.random_password.db.result
  })
  secret_string_wo_version = var.db_password_version
}

resource "aws_secretsmanager_secret" "app" {
  name                    = "kkn-board/${var.environment}/app"
  description             = "앱 설정 (DB 접속 URL)"
  recovery_window_in_days = 7
}

resource "aws_secretsmanager_secret_version" "app" {
  secret_id = aws_secretsmanager_secret.app.id
  secret_string = jsonencode({
    SPRING_DATASOURCE_URL = "jdbc:mysql://${aws_db_instance.main.endpoint}/boarddb?useSSL=true&useUnicode=true&serverTimezone=Asia/Seoul"
  })
}
