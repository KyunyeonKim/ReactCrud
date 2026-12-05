# kkn-board 작업 현황

React(프론트) + Spring Boot(백엔드) 게시판 프로젝트를 Docker / Kubernetes / AWS EKS로 배포할 수 있게 세팅한 기록입니다.
프론트 레포: [kkn-board-web](https://github.com/KyunyeonKim/kkn-board-web) · 백엔드 레포: [kkn-board-api](https://github.com/KyunyeonKim/kkn-board-api)  
(이름 규칙: 김규년 Kim Kyu-nyeon → `kkn`)

마지막 업데이트: 2026-12-02

---

## 1. 전체 구조

```
[로컬]  브라우저 → npm start 개발 서버(:3000) ─proxy /api─▶ kkn-board-api(:8080) → kkn-board-db(:3307)
[AWS]   브라우저 → CloudFront ─/*────▶ S3 (React 빌드 파일)
                             └─/api/*─▶ ALB(Kubernetes Gateway) → kkn-board-api Pod ×2 → MySQL
```

- **nginx 없음 (2026-12-02 제거).** 화면은 정적 파일이라 개발 서버(로컬) / S3(AWS)가 내려주고,
  `/api` 경로 나누기는 개발 서버 proxy(로컬) / CloudFront + Gateway API(AWS)가 담당합니다.
- 두 레포는 독립적으로 배포됩니다. React는 `/api` 상대경로 호출, DB 정보는 환경변수 주입.
- 구조도는 각 레포 README에 있습니다.

## 2. 완료한 작업

| 단계 | 내용 | 상태 |
|---|---|---|
| Docker | 백엔드 Dockerfile, docker-compose (Spring + MySQL) | ✅ 로컬 실행 확인 |
| 로컬 Kubernetes | 백엔드 kustomize base (`kubectl apply -k k8s/`) | ⬜ 파일만 작성, 미실행 |
| VS Code | 두 레포 워크스페이스, F5로 Spring + npm start | ✅ 열림 확인 |
| 비밀값 분리 | 비밀번호를 Git 밖 파일로 분리, `*.example`만 커밋 | ✅ |
| nginx 제거 | 프론트 Docker·nginx·K8s 삭제, CORS를 설정 파일로 이동 | ✅ 코드 반영 (로컬 재확인 필요) |
| 앱 운영 준비 | Actuator 프로브 · Flyway(V1) · graceful shutdown · non-root 컨테이너 | ✅ 코드 반영 (실행 확인 필요) |
| CI/CD | GitHub Actions(ci·cd, OIDC) → ECR → ArgoCD GitOps | ⬜ 파일만 작성 |
| 운영 인프라 | Terraform: VPC 2AZ · EKS Auto Mode · RDS Multi-AZ · Secrets Manager · ECR · CloudFront(VPC origin) · WAF · 알람 | ⬜ 파일만 작성, 미실행 (요금 발생) |

### 2026-12-01 로컬 Docker 검증 결과 (nginx 제거 전 구성)
- http://localhost:3000 화면 표시 ✅
- 프론트 → 백엔드 API (`/api/board`) 200 ✅
- 글쓰기 → MySQL 저장 → 목록/상세 표시 ✅
- 새로고침(`/read-board/1` 직접 접속) ✅

## 3. 실행 방법

### 처음 한 번: 비밀값 파일 만들기
```bash
cd ~/kkn-board-api
cp .env.example .env                                                     # Docker Compose / VS Code
cp config/application.properties.example config/application.properties   # IDE에서 로컬 MySQL로 실행
cp k8s/db-secret.env.example k8s/db-secret.env                           # Kubernetes
# 각 파일에 비밀번호를 채우세요
```

### 로컬 실행
```bash
cd ~/kkn-board-api      && docker compose up -d --build   # Spring + DB
cd ~/kkn-board-web && npm install && npm start       # 화면 → http://localhost:3000
```
끄기: 백엔드 폴더에서 `docker compose down` (DB 데이터까지 지우려면 `down -v`)

### VS Code
`code ~/kkn-board-api/kkn-board.code-workspace` → F5 → "풀스택 실행"
(처음 한 번 Tasks: Run Task → `npm install`)

### 로컬 Kubernetes / AWS EKS
- 로컬 K8s: 백엔드 `DOCKER_K8S.md`
- AWS: 백엔드 `aws/README.md` → 프론트 `aws/` 스크립트

## 4. 비밀값 관리

**운영:** DB 비밀번호는 Terraform이 임시 생성해 RDS·Secrets Manager에만 저장(state에도 없음) → External Secrets가 K8s Secret으로 동기화.
AWS 접근은 키 없이 GitHub OIDC · EKS Pod Identity. 자세한 표는 백엔드 README "비밀번호 · AWS 키는 어디에?".

**로컬 (Git에 올리지 않는 파일):**

| 파일 | 용도 |
|---|---|
| `kkn-board-api/.env` | Docker Compose, VS Code 실행용 DB 비밀번호 |
| `kkn-board-api/config/application.properties` | IDE에서 로컬 MySQL 접속 계정 |
| `kkn-board-api/k8s/db-secret.env` | Kubernetes Secret 생성용 |

모두 `.gitignore`에 등록되어 있고, 레포에는 빈 값의 `*.example`만 있습니다.

## 5. 트러블슈팅 기록

| 증상 | 원인 | 해결 |
|---|---|---|
| `Cannot connect to the Docker daemon` | Docker Desktop이 꺼져 있음 | `open -a Docker` 후 고래 아이콘 확인 |
| 화면은 뜨는데 `/api` 502 Bad Gateway | 백엔드가 DB 접속 실패로 종료 (`Access denied for user 'board'`) | MySQL은 볼륨 최초 생성 때만 비밀번호를 설정함 → 예전 비밀번호가 남아 있었음. `docker compose down -v` 로 Docker DB를 초기화 후 재실행 |
| 백엔드 재생성 후 프론트만 502 | (nginx 제거 전) nginx가 시작할 때 백엔드 IP를 기억함 | 2026-12-02 nginx 제거로 해당 없음 |

## 6. 남은 일 (TODO)

**바로 할 수 있는 것**
- [ ] 앱 버그: 글쓰기 시 게시판 종류 기본값이 저장되지 않음 (상세 화면 "타입 미지정")
- [ ] 앱 버그: 상세 화면 생성일/수정일 컬럼이 엔티티에 없음
- [ ] 로컬 Kubernetes(Docker Desktop) 실제 배포 확인
- [ ] nginx 제거 후 로컬 재확인 (`docker compose` + `npm start`로 글쓰기까지)

- [ ] 멀티테넌트 로컬 확인 (`docker compose down -v` 후 `curl -H "Host: a.localhost" ...`)

**운영 구축할 때**
- [ ] `terraform plan` 으로 검증 (Terraform 코드는 실행 검증 전)
- [ ] `terraform apply` → `infra/scripts/bootstrap.sh` → GitHub Variables 등록
- [ ] 인프라 코드(`infra/`)를 별도 레포로 분리, dev/prod 환경 분리
- [ ] CloudFront → 내부 ALB 구간 HTTPS (도메인 + ACM)

**보안 참고**
- 예전 커밋(`main` 기록)의 `application.properties`에 로컬 MySQL 계정(root)이 남아 있습니다.
  현재 파일에서는 제거했지만 기록에는 남아 있으므로 로컬 MySQL root 비밀번호를 바꾸는 것을 권장합니다.

## 7. 변경 이력

| 날짜 | 변경 |
|---|---|
| 2026-11-15 | Docker / docker-compose / 로컬 K8s 세팅, VS Code 워크스페이스 |
| 2026-11-28 | AWS EKS Auto Mode + Kubernetes Gateway API 설정 |
| 2026-11-29 | 비밀번호를 Git에서 분리 (`.env`, `*.example`) |
| 2026-12-01 | 로컬 Docker 동작 확인, 레포 이름 `kkn-board-api` / `kkn-board-web`, README·구조도 |
| 2026-12-05 | **도메인별 DB 스키마(멀티테넌트)**: Host → 스키마(`TENANT_MAPPING`), Hibernate SCHEMA 멀티테넌시, 스키마별 Flyway, CloudFront 다중 도메인 + Host 전달. 강의 노트 개념 반영(안티 어피니티 · arm64 선호 · emptyDir) |
| 2026-12-02 | **운영 구성 세팅**: Actuator·Flyway·graceful shutdown, `k8s/prod`(RDS·External Secrets·HPA·PDB), Terraform(`infra/terraform`), ArgoCD, GitHub Actions OIDC CI/CD. 학습용 `aws/`·`k8s/eks`·프론트 CloudFormation 은 Terraform으로 대체 |
| 2026-12-02 | **nginx 제거**: 로컬은 `npm start` proxy, AWS 화면은 S3 + CloudFront, `/api`는 CloudFront → ALB Gateway. 프론트 Dockerfile·nginx·compose·K8s 삭제, 백엔드 CORS를 `WebConfig` + `app.cors.allowed-origins`로 이동 |
| 2026-12-05 | **테넌트별 배포**: Helm 차트 1개(`deploy/chart`) + `deploy/tenants/*.yaml` → ArgoCD ApplicationSet이 테넌트마다 Deployment·HPA·HTTPRoute·전용 NodePool 생성. `k8s/prod` 대체. 배포 실습 가이드(`docs/DEPLOY_GUIDE.md`), `teardown.sh` |
| 2026-12-05 | **JPA → MyBatis 전환**: `BoardMapper`(인터페이스) + `mapper/BoardMapper.xml`(SQL), 테넌트 스키마 전환을 Hibernate 대신 `TenantAwareDataSource`(setCatalog)로, 없는 글 404, 기본 DB URL `sys` → `boarddb` |
| 2026-12-05 | **로컬 폴더 이름 정리**: `~/ReactCrud` → `~/kkn-board-api`, `~/reactcrudpront` → `~/kkn-board-web`. Maven artifactId `boardback` → `kkn-board-api`, npm name `crudproject` → `kkn-board-web` |
