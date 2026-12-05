output "cluster_name" {
  value = module.eks.cluster_name
}

output "configure_kubectl" {
  value = "aws eks update-kubeconfig --region ${var.region} --name ${module.eks.cluster_name}"
}

output "ecr_repository_url" {
  value = aws_ecr_repository.api.repository_url
}

output "rds_endpoint" {
  value = aws_db_instance.main.endpoint
}

output "web_bucket" {
  value = aws_s3_bucket.web.bucket
}

output "cloudfront_distribution_id" {
  value = aws_cloudfront_distribution.web.id
}

output "site_url" {
  value = local.use_domain ? "https://${try(var.domain_names[0], "")}" : "https://${aws_cloudfront_distribution.web.domain_name}"
}

# GitHub 레포 Settings → Secrets and variables → Actions → Variables 에 등록할 값 (비밀값 아님)
output "github_variables" {
  value = {
    "kkn-board-api" = {
      AWS_ROLE_ARN = aws_iam_role.github_api.arn
      ECR_REGISTRY = split("/", aws_ecr_repository.api.repository_url)[0]
    }
    "kkn-board-web" = {
      AWS_ROLE_ARN               = aws_iam_role.github_web.arn
      S3_BUCKET                  = aws_s3_bucket.web.bucket
      CLOUDFRONT_DISTRIBUTION_ID = aws_cloudfront_distribution.web.id
    }
  }
}
