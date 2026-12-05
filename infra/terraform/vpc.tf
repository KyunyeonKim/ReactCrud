# VPC: 2개 AZ × (public / private(app) / database) 서브넷
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.0"

  name = local.name
  cidr = "10.20.0.0/16"
  azs  = local.azs

  public_subnets   = ["10.20.0.0/24", "10.20.1.0/24"]
  private_subnets  = ["10.20.10.0/23", "10.20.12.0/23"]
  database_subnets = ["10.20.20.0/24", "10.20.21.0/24"]

  # AZ마다 NAT 1개 (한 AZ 장애에도 다른 AZ는 외부 통신 가능)
  enable_nat_gateway     = true
  one_nat_gateway_per_az = true

  create_database_subnet_group           = true
  create_database_subnet_route_table     = true
  create_database_internet_gateway_route = false # DB는 인터넷과 완전 차단

  enable_dns_hostnames = true
  enable_dns_support   = true

  # EKS Auto Mode가 로드밸런서를 둘 서브넷을 찾는 태그
  public_subnet_tags  = { "kubernetes.io/role/elb" = 1 }
  private_subnet_tags = { "kubernetes.io/role/internal-elb" = 1 }
}
