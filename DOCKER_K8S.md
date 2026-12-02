# Docker / Kubernetes (백엔드)

## 구성
- `Dockerfile` : Maven 빌드 → JRE 11 실행 이미지 (`kkn-board-api:1.0`)
- `docker-compose.yml` : MySQL 8 + 백엔드. DB 접속정보는 `SPRING_DATASOURCE_*` 환경변수로 주입
- `k8s/` : 로컬 쿠버네티스용 (namespace · MySQL StatefulSet · API)
- `k8s/prod/` : 운영용 (RDS · External Secrets · HPA · PDB · Gateway HTTPRoute) — ArgoCD가 배포

로컬에서 IDE로 실행할 땐 기존 `application.properties`(localhost:3306) 그대로 동작합니다.

## 비밀값 설정 (처음 한 번)
비밀번호는 Git에 올리지 않습니다. 예시 파일을 복사해서 채우세요.
```bash
cp .env.example .env                                   # Docker Compose / VS Code
cp config/application.properties.example config/application.properties   # IDE에서 로컬 MySQL로 실행
cp k8s/db-secret.env.example k8s/db-secret.env         # 쿠버네티스
```

## Docker Compose
```bash
docker compose up -d --build        # Spring + DB (화면은 프론트 레포에서 npm start)
curl http://localhost:8080/api/board
docker compose down                 # 데이터까지 지우려면 down -v
```
MySQL은 호스트 3307 포트로 열려 있습니다. 계정·비밀번호는 `.env` 파일에 있습니다.

## Kubernetes (백엔드만, 화면은 npm start)
```bash
docker build -t kkn-board-api:1.0 .
# Docker Desktop k8s: 그대로 사용 가능
# minikube:          minikube image load kkn-board-api:1.0
# 그 외 클러스터:     docker tag/push 후 k8s/20-kkn-board-api.yaml의 image 수정

kubectl apply -k k8s/
kubectl -n kkn-board get pods -w
kubectl -n kkn-board port-forward svc/kkn-board-api 8080:8080   # 프론트 npm start 가 여기로 proxy
```
MySQL은 PVC(1Gi)를 쓰므로 클러스터에 기본 StorageClass가 있어야 합니다.
DB 비밀번호는 `k8s/db-secret.env`(Git 제외)에서 Secret으로 생성됩니다.

## 운영 (AWS)
Terraform(`infra/terraform`) + ArgoCD로 구축합니다. 순서와 비밀 관리는 README의 **운영 인프라** 장을 보세요.
