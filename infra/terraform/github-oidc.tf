# GitHub Actions → AWS 접속: OIDC (매번 15분~1시간짜리 임시 자격증명 발급)
# → GitHub Secrets에 AWS 액세스 키를 저장하지 않습니다.
resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

data "aws_iam_policy_document" "github_trust" {
  # GitHub 레포 고유 ID (이름이 바뀌어도 그대로). gh api repos/<owner>/<repo> --jq .id
  for_each = {
    api = { name = "kkn-board-api", id = "700335955" }
    web = { name = "kkn-board-web", id = "701681970" }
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
    # GitHub는 2026-07 이후 새로 만들거나 이름을 바꾼 레포에 "불변 ID" 형식 sub를 발급한다
    #   예전: repo:<owner>/<repo>:ref:refs/heads/main
    #   새것: repo:<owner>@<owner_id>/<repo>@<repo_id>:ref:refs/heads/main
    # 두 형식 모두 허용 (그 외 브랜치·PR은 여전히 거부)
    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values = [
        "repo:${var.github_owner}/${each.value.name}:ref:refs/heads/main",
        "repo:${var.github_owner}@${var.github_owner_id}/${each.value.name}@${each.value.id}:ref:refs/heads/main",
      ]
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
