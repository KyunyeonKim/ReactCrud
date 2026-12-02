#!/usr/bin/env bash
# EKS 클러스터 + Gateway 생성 (약 15~20분, 이때부터 요금 발생)
set -euo pipefail
cd "$(dirname "$0")"
CLUSTER=kkn-board
REGION=ap-northeast-2

echo "▶ 1/4 EKS Auto Mode 클러스터 생성"
eksctl create cluster -f eksctl-cluster.yaml

echo "▶ 2/4 Gateway API 켜기 (CRD는 AWS가 관리)"
aws eks update-cluster-config --name "$CLUSTER" --region "$REGION" \
  --kubernetes-network-config '{"elasticLoadBalancing":{"enabled":true,"gatewayApi":{"crds":{"managed":true}}}}'
aws eks wait cluster-active --name "$CLUSTER" --region "$REGION"
until kubectl get crd gateways.gateway.networking.k8s.io >/dev/null 2>&1; do echo "  Gateway API CRD 대기 중..."; sleep 10; done

echo "▶ 3/4 네임스페이스, 디스크, GatewayClass"
kubectl apply -f platform/00-namespace.yaml -f platform/10-storageclass.yaml -f platform/20-gatewayclass.yaml
kubectl wait --for=condition=Accepted gatewayclass/kkn-board-alb --timeout=180s

echo "▶ 4/4 Gateway(ALB) 생성"
kubectl apply -f platform/30-gateway.yaml

echo "✅ 완료. 다음: ./k8s/eks/deploy.sh (백엔드) → 프론트 레포 ./aws/create-frontend.sh, ./aws/deploy.sh"
