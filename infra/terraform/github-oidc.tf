# GitHub Actions → AWS 접속: OIDC (매번 15분~1시간짜리 임시 자격증명 발급)
# → GitHub Secrets에 AWS 액세스 키를 저장하지 않습니다.
resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

data "aws_iam_policy_document" "github_trust" {
  for_each = {
    api = "kkn-board-api"
    web = "kkn-board-web"
  }
  statement {
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github.arn]
    }
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }
    # main 브랜치에서 실행된 워크플로만 허용
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:${var.github_owner}/${each.value}:ref:refs/heads/main"]
    }
  }
}

# 백엔드: ECR에 이미지 푸시만 가능
resource "aws_iam_role" "github_api" {
  name               = "${local.name}-github-api"
  assume_role_policy = data.aws_iam_policy_document.github_trust["api"].json
}

resource "aws_iam_role_policy" "github_api" {
  role = aws_iam_role.github_api.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      { Effect = "Allow", Action = "ecr:GetAuthorizationToken", Resource = "*" },
      {
        Effect = "Allow"
        Action = ["ecr:BatchCheckLayerAvailability", "ecr:InitiateLayerUpload", "ecr:UploadLayerPart",
        "ecr:CompleteLayerUpload", "ecr:PutImage", "ecr:BatchGetImage", "ecr:DescribeImages"]
        Resource = aws_ecr_repository.api.arn
      }
    ]
  })
}

# 프론트: S3 업로드 + CloudFront 캐시 갱신만 가능
resource "aws_iam_role" "github_web" {
  name               = "${local.name}-github-web"
  assume_role_policy = data.aws_iam_policy_document.github_trust["web"].json
}

resource "aws_iam_role_policy" "github_web" {
  role = aws_iam_role.github_web.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      { Effect = "Allow", Action = ["s3:ListBucket"], Resource = aws_s3_bucket.web.arn },
      { Effect = "Allow", Action = ["s3:PutObject", "s3:DeleteObject", "s3:GetObject"], Resource = "${aws_s3_bucket.web.arn}/*" },
      { Effect = "Allow", Action = ["cloudfront:CreateInvalidation"], Resource = aws_cloudfront_distribution.web.arn }
    ]
  })
}
