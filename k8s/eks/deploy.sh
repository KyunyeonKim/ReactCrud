#!/usr/bin/env bash
# 백엔드 이미지를 ECR에 올리고 EKS에 배포
set -euo pipefail
REGION=${REGION:-ap-northeast-2}
REPO=kkn-board-api
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
REGISTRY="$ACCOUNT_ID.dkr.ecr.$REGION.amazonaws.com"
cd "$(dirname "$0")/../.."

aws ecr describe-repositories --repository-names "$REPO" --region "$REGION" >/dev/null 2>&1 \
  || aws ecr create-repository --repository-name "$REPO" --region "$REGION" >/dev/null
aws ecr get-login-password --region "$REGION" | docker login --username AWS --password-stdin "$REGISTRY"

# 맥(arm64)·AWS 노드(amd64) 둘 다 돌도록 멀티 아키텍처로 빌드
docker buildx build --platform linux/amd64,linux/arm64 -t "$REGISTRY/$REPO:1.0" --push .

kubectl kustomize k8s/eks | sed "s#REGISTRY/#$REGISTRY/#g" | kubectl apply -f -
kubectl -n kkn-board rollout restart deployment/$REPO
kubectl -n kkn-board rollout status deployment/$REPO --timeout=300s
