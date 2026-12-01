# AWS EKS + Kubernetes Gateway API

## 구조
```
인터넷
  │
  ▼
ALB (Gateway: kky-board-gateway)          ← aws/platform/  (공용 인프라)
  ├─ /api/*  → kky-board-api (Spring)      ← ReactCrud/k8s/eks/httproute.yaml
  └─ /*      → kky-board-web (React)       ← reactcrudpront/k8s/eks/httproute.yaml
                     │
                     ▼
               kky-board-db (MySQL, EBS gp3 디스크)
```
- **GatewayClass / Gateway**: "ALB 하나를 입구로 만든다" — 인프라 담당(이 폴더)
- **HTTPRoute**: "이 경로는 내 서비스로" — 각 앱 레포가 자기 것만 관리
- **EKS Auto Mode**: 노드, ALB(Gateway API), EBS 디스크를 AWS가 관리 → 별도 컨트롤러 설치 없음
- 이미지는 ECR(`kky-board-api`, `kky-board-web`)에 올라갑니다.

## 준비물
- AWS CLI (`aws configure`로 로그인), `eksctl`, `kubectl`, Docker Desktop
- 리전: 서울(`ap-northeast-2`). 바꾸려면 스크립트와 `eksctl-cluster.yaml`의 리전을 함께 수정

## 순서
```bash
cd ~/ReactCrud      && ./aws/create-cluster.sh   # 15~20분
cd ~/ReactCrud      && ./k8s/eks/deploy.sh
cd ~/reactcrudpront && ./k8s/eks/deploy.sh       # 마지막에 http://...elb.amazonaws.com 주소 출력
```
ALB가 실제로 생성돼 주소가 응답하기까지 몇 분 더 걸릴 수 있습니다.
```bash
kubectl -n kky-board get gateway,httproute,pods
```

## 비용 (켜져 있는 동안 계속 발생)
- EKS 클러스터 기본 요금 + Auto Mode 관리 요금 + EC2 노드
- ALB 1개, EBS 디스크 1Gi, ECR 저장 용량
공부용이면 **다 본 뒤 바로 `./aws/delete-cluster.sh`** 로 지우세요.

## 참고
- DB는 클러스터 안 MySQL(StatefulSet)입니다. 실서비스라면 Amazon RDS로 빼는 게 일반적입니다.
- HTTP(80)만 열려 있습니다. HTTPS는 도메인 + ACM 인증서를 만든 뒤 Gateway에 443 리스너를 추가하면 됩니다.
