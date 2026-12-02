# 알람 → SNS → 이메일
resource "aws_sns_topic" "alarms" {
  name = "${local.name}-alarms"
}

resource "aws_sns_topic_subscription" "email" {
  count     = var.alarm_email == "" ? 0 : 1
  topic_arn = aws_sns_topic.alarms.arn
  protocol  = "email"
  endpoint  = var.alarm_email
}

locals {
  rds_alarms = {
    cpu-high = {
      metric = "CPUUtilization", stat = "Average", op = "GreaterThanThreshold", threshold = 80
      desc   = "RDS CPU 80% 초과 (10분)"
    }
    storage-low = {
      metric = "FreeStorageSpace", stat = "Minimum", op = "LessThanThreshold", threshold = 2147483648
      desc   = "RDS 남은 디스크 2GB 미만"
    }
    connections-high = {
      metric = "DatabaseConnections", stat = "Maximum", op = "GreaterThanThreshold", threshold = 60
      desc   = "RDS 연결 수 60 초과"
    }
  }
}

resource "aws_cloudwatch_metric_alarm" "rds" {
  for_each            = local.rds_alarms
  alarm_name          = "${local.name}-rds-${each.key}"
  alarm_description   = each.value.desc
  namespace           = "AWS/RDS"
  metric_name         = each.value.metric
  statistic           = each.value.stat
  comparison_operator = each.value.op
  threshold           = each.value.threshold
  period              = 300
  evaluation_periods  = 2
  dimensions          = { DBInstanceIdentifier = aws_db_instance.main.identifier }
  alarm_actions       = [aws_sns_topic.alarms.arn]
  ok_actions          = [aws_sns_topic.alarms.arn]
}
