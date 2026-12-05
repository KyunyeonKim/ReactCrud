#!/usr/bin/env bash
# 운영 환경 최초 구축 (terraform apply 1차가 끝난 뒤 실행)
#  1) kubectl 연결  2) Gateway API 켜기  3) Gateway(내부 ALB)·SecretStore  4) ArgoCD 앱 등록
#  5) ALB가 생기면 CloudFront /api 오리진 연결 (terraform apply 2차)
set -euo pipefail
cd "$(dirname "$0")/.."
TF=terraform
REGION=$($TF -chdir=terraform output -raw configure_kubectl | sed -E 's/.*--region ([^ ]+).*/\1/')
CLUSTER=$($TF -chdir=terraform output -raw cluster_name)

echo "▶ 1/5 kubectl 연결"
aws eks update-kubeconfig --region "$REGION" --name "$CLUSTER"

echo "▶ 2/5 Gateway API 켜기 (CRD는 AWS가 관리)"
aws eks update-cluster-config --region "$REGION" --name "$CLUSTER" \
  --kubernetes-network-config '{"elasticLoadBalancing":{"enabled":true,"gatewayApi":{"crds":{"managed":true}}}}' >/dev/null || true
aws eks wait cluster-active --region "$REGION" --name "$CLUSTER"
until kubectl get crd gateways.gateway.networking.k8s.io >/dev/null 2>&1; do echo "  Gateway API CRD 대기..."; sleep 10; done

echo "▶ 3/5 GatewayClass · 내부 ALB Gateway · SecretStore"
kubectl apply -f k8s-platform/00-gatewayclass.yaml
kubectl wait --for=condition=Accepted gatewayclass/kkn-board-alb --timeout=180s
kubectl apply -f k8s-platform/10-gateway.yaml -f k8s-platform/20-cluster-secret-store.yaml

echo "▶ 4/5 ArgoCD 등록 (공용 Secret + 테넌트별 ApplicationSet)"
kubectl apply -f argocd/

echo "▶ 5/5 ALB 주소 대기 → CloudFront /api 연결"
DNS=""
until [ -n "$DNS" ]; do
  DNS=$(kubectl -n kkn-board get gateway kkn-board-gateway -o jsonpath='{.status.addresses[0].value}' 2>/dev/null || true)
  [ -n "$DNS" ] || { echo "  ALB 생성 대기..."; sleep 15; }
done
ARN=$(aws elbv2 describe-load-balancers --region "$REGION" \
  --query "LoadBalancers[?DNSName=='$DNS'].LoadBalancerArn | [0]" --output text)
cat > terraform/api-origin.auto.tfvars <<TFV
api_alb_arn      = "$ARN"
api_alb_dns_name = "$DNS"
TFV
$TF -chdir=terraform apply

echo "✅ 완료"
$TF -chdir=terraform output site_url
echo "GitHub 레포 Variables 에 등록할 값:"
$TF -chdir=terraform output github_variables
