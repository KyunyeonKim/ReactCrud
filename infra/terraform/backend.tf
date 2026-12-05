# 운영에서는 state를 S3에 보관하세요 (암호화 + 잠금). 버킷은 미리 한 번 만들어 둡니다.
# terraform {
#   backend "s3" {
#     bucket       = "kkn-board-tfstate-<ACCOUNT_ID>"
#     key          = "prod/terraform.tfstate"
#     region       = "ap-northeast-2"
#     encrypt      = true
#     use_lockfile = true
#   }
# }
