resource "aws_ecr_repository" "api" {
  name                 = "kkn-board-api"
  image_tag_mutability = "IMMUTABLE" # 같은 태그로 덮어쓰기 금지 (커밋 해시 태그)

  image_scanning_configuration {
    scan_on_push = true # 푸시할 때 취약점 스캔
  }

  encryption_configuration {
    encryption_type = "AES256"
  }
}

resource "aws_ecr_lifecycle_policy" "api" {
  repository = aws_ecr_repository.api.name
  policy = jsonencode({
    rules = [{
      rulePriority = 1
      description  = "최근 30개 이미지만 보관"
      selection = {
        tagStatus   = "any"
        countType   = "imageCountMoreThan"
        countNumber = 30
      }
      action = { type = "expire" }
    }]
  })
}
