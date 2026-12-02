# AWS EKS + Kubernetes Gateway API

## 구조
```
인터넷
  │
  ▼
CloudFront (프론트 레포 aws/cloudfront.yaml)
  ├─ /*      → S3 (React 빌드 파일)
  └─ /api/*  → ALB (Gateway: kkn-board-gateway)         ← aws/platform/  (이 폴더)
                 └─ HTTPRoute /api → kkn-board-api Pod  ← k8s/eks/httproute.yaml
                                        │
                                        ▼
                                  kkn-board-db (MySQL, EBS gp3)
```
- **nginx·프론트 Pod 없음**: 화면은 S3 정적 파일, 경로 나누기는 CloudFront와 Gateway가 담당
- **GatewayClass / Gateway**: ALB 하나를 API 입구로 — 인프라 담당(이 폴더)
- **HTTPRoute**: `/api` → Spring — 백엔드 레포 `k8s/eks/`
- **EKS Auto Mode**: 노드, ALB(Gateway API), EBS 디스크를 AWS가 관리
- 백엔드 이미지는 ECR(`kkn-board-api`), 프론트는 S3

## 준비물
- AWS CLI (`aws configure`로 로그인), `eksctl`, `kubectl`, Docker Desktop
- 리전: 서울(`ap-northeast-2`). 바꾸려면 스크립트와 `eksctl-cluster.yaml`의 리전을 함께 수정

## 순서
```bash
cd ~/ReactCrud      && ./aws/create-cluster.sh   # 15~20분
cd ~/ReactCrud      && ./k8s/eks/deploy.sh
cd ~/reactcrudpront && ./aws/create-frontend.sh  # S3 + CloudFront (5~15분)
cd ~/reactcrudpront && ./aws/deploy.sh           # 빌드 → S3 업로드, 마지막에 https://...cloudfront.net 주소 출력
```
ALB가 실제로 생성돼 주소가 응답하기까지 몇 분 더 걸릴 수 있습니다.
```bash
kubectl -n kkn-board get gateway,httproute,pods
```

## 비용 (켜져 있는 동안 계속 발생)
- EKS 클러스터 기본 요금 + Auto Mode 관리 요금 + EC2 노드
- ALB 1개, EBS 디스크 1Gi, ECR 저장 용량, CloudFront·S3(사용량만큼)
공부용이면 **다 본 뒤 바로** 프론트 `./aws/delete-frontend.sh` → `./aws/delete-cluster.sh` 로 지우세요.

## 참고
- DB는 클러스터 안 MySQL(StatefulSet)입니다. 실서비스라면 Amazon RDS로 빼는 게 일반적입니다.
- 사용자 ↔ CloudFront 구간은 HTTPS입니다. CloudFront ↔ ALB 구간은 HTTP(80)이며, 도메인 + ACM 인증서를 붙이면 HTTPS로 바꿀 수 있습니다.
