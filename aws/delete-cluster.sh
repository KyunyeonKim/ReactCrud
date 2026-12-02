#!/usr/bin/env bash
# 전부 삭제 (요금 중지). ALB·EBS가 남지 않도록 쿠버네티스 리소스부터 지웁니다.
set -euo pipefail
cd "$(dirname "$0")"
CLUSTER=kkn-board
REGION=ap-northeast-2

echo "※ 프론트(CloudFront+S3)는 프론트 레포의 ./aws/delete-frontend.sh 로 따로 삭제하세요."
echo "▶ 1/3 라우트·Gateway 삭제 (ALB 제거)"
kubectl -n kkn-board delete httproute --all --ignore-not-found
kubectl delete -f platform/30-gateway.yaml --ignore-not-found
echo "▶ 2/3 앱·DB 삭제 (EBS 디스크 제거)"
kubectl delete namespace kkn-board --ignore-not-found --wait=true
echo "▶ 3/3 클러스터 삭제"
eksctl delete cluster --name "$CLUSTER" --region "$REGION" --wait

echo "✅ 삭제 완료. ECR 이미지 저장소는 남아 있으니 필요하면 지우세요:"
echo "   aws ecr delete-repository --repository-name kkn-board-api --force --region $REGION"
echo "   (프론트는 ECR을 쓰지 않습니다 - S3 + CloudFront)"
