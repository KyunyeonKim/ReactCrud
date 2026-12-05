variable "region" {
  type    = string
  default = "ap-northeast-2"
}

variable "environment" {
  type    = string
  default = "prod"
}

variable "kubernetes_version" {
  type    = string
  default = "1.35"
}

variable "github_owner_id" {
  description = "GitHub 계정 고유 ID (gh api users/<owner> --jq .id)"
  type        = string
  default     = "127073999"
}

variable "github_owner" {
  description = "GitHub 계정 (OIDC로 배포 권한을 줄 대상)"
  type        = string
  default     = "KyunyeonKim"
}

variable "admin_cidrs" {
  description = "kubectl로 EKS API에 접속할 수 있는 IP 대역 (예: 내 집 IP/32)"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

# ---- DB ----
variable "db_instance_class" {
  type    = string
  default = "db.t4g.micro"
}

variable "db_multi_az" {
  description = "AZ 장애 시 자동 전환 (운영 true 권장, 비용 2배)"
  type        = bool
  default     = true
}

variable "db_deletion_protection" {
  type    = bool
  default = true
}

variable "db_password_version" {
  description = "DB 비밀번호를 바꾸고 싶을 때 1씩 올리면 새 비밀번호가 생성·적용됩니다"
  type        = number
  default     = 1
}

# ---- 도메인 (선택) ----
variable "domain_names" {
  description = "CloudFront에 붙일 도메인 목록 (테넌트 도메인 포함). 첫 번째가 대표. 비우면 CloudFront 기본 주소"
  type        = list(string)
  default     = []
  # 예) ["board.example.com", "a.board.example.com", "b.board.example.com"]
}

variable "hosted_zone_id" {
  description = "domain_names가 속한 Route 53 호스팅 영역 ID (모든 도메인이 같은 영역에 있다고 가정)"
  type        = string
  default     = ""
}

# ---- API 오리진 (2단계: Gateway가 ALB를 만든 뒤 bootstrap.sh가 채움) ----
variable "api_alb_arn" {
  type    = string
  default = ""
}

variable "api_alb_dns_name" {
  type    = string
  default = ""
}

# ---- 알람 ----
variable "alarm_email" {
  description = "알람을 받을 이메일 (비우면 구독 안 함)"
  type        = string
  default     = ""
}
