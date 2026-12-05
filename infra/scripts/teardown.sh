#!/usr/bin/env bash
# 운영 환경 전체 삭제 (요금 중단)
#  순서가 중요: 쿠버네티스가 만든 ALB·노드를 먼저 지워야 VPC 삭제가 막히지 않음
#  1) ArgoCD 앱 삭제 (테넌트 Pod·전용 노드풀 정리)  2) Gateway 삭제 (내부 ALB 정리)
#  3) S3 웹 버킷 비우기  4) terraform destroy
set -euo pipefail
cd "$(dirname "$0")/.."
TF=terraform

read -r -p "정말 kkn-board 운영 환경을 전부 삭제할까요? (delete 입력) " ANSWER
[ "$ANSWER" = "delete" ] || { echo "취소했습니다."; exit 1; }

echo "▶ 1/4 ArgoCD 앱 삭제"
kubectl delete -f argocd/ --ignore-not-found --wait=true
kubectl -n argocd wait --for=delete application -l kkn-board/tenant --timeout=300s 2>/dev/null || true

echo "▶ 2/4 Gateway(내부 ALB) 삭제"
kubectl delete -f k8s-platform/10-gateway.yaml --ignore-not-found --wait=true
echo "  ALB 정리 대기 (60초)"; sleep 60

echo "▶ 3/4 S3 웹 버킷 비우기 (버전 포함)"
BUCKET=$($TF -chdir=terraform output -raw web_bucket 2>/dev/null || true)
if [ -n "$BUCKET" ]; then
  aws s3 rm "s3://$BUCKET" --recursive || true
  while :; do
    JSON=$(aws s3api list-object-versions --bucket "$BUCKET" --max-items 500 \
      --query '{Objects: [Versions[].{Key:Key,VersionId:VersionId}, DeleteMarkers[].{Key:Key,VersionId:VersionId}][] }' --output json)
    COUNT=$(echo "$JSON" | python3 -c 'import json,sys; print(len(json.load(sys.stdin).get("Objects") or []))')
    [ "$COUNT" = "0" ] && break
    aws s3api delete-objects --bucket "$BUCKET" --delete "$JSON" >/dev/null
  done
fi

echo "▶ 4/4 terraform destroy"
rm -f terraform/api-origin.auto.tfvars
$TF -chdir=terraform destroy

echo "✅ 삭제 완료. 남는 것: tfstate 버킷, RDS 최종 스냅샷, Secrets Manager(7일 후 자동 삭제)"
