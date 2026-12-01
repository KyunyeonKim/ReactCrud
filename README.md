# kky-board-api

kky-board 게시판의 **백엔드**입니다. Spring Boot + MySQL로 게시판 CRUD API를 제공하고,
Docker / Kubernetes / AWS EKS로 배포할 수 있게 구성했습니다.

- 프론트엔드 레포: [kky-board-web (reactcrudpront)](https://github.com/KyunyeonKim/reactcrudpront)
- 작업 기록: [WORK_LOG.md](WORK_LOG.md)

## 기술 스택
| 구분 | 사용 기술 |
|---|---|
| 언어 / 프레임워크 | Java 11, Spring Boot 2.7, Spring Data JPA |
| DB | MySQL 8 |
| 컨테이너 | Docker, Docker Compose |
| 오케스트레이션 | Kubernetes (kustomize), AWS EKS Auto Mode |
| 트래픽 진입 | Kubernetes Gateway API (AWS ALB) |
| 개발 환경 | VS Code 워크스페이스 |

## 아키텍처

### 현재 (로컬 Docker Compose) — ✅ 동작 확인
```
브라우저 → kky-board-web (React+nginx :3000)
              │ /api/*
              ▼
           kky-board-api (Spring :8080) → kky-board-db (MySQL :3307)
```

### 목표 (AWS)
```
인터넷
  │
  ▼
ALB  ← Kubernetes Gateway API (kky-board-gateway)
  ├─ /api/*  → kky-board-api  (Pod ×2)
  └─ /*      → kky-board-web  (Pod ×2)
                    │
                    ▼
               Amazon RDS (MySQL)        ← 지금은 클러스터 안 MySQL, 추후 RDS로 분리
이미지: Amazon ECR / 비밀값: AWS Secrets Manager (예정)
```

## 레포 구조
```
.
├── src/                      Spring Boot 소스 (게시판 API: /api/board)
├── Dockerfile                Maven 빌드 → JRE 11 실행 이미지
├── docker-compose.yml        로컬 실행: MySQL + API
├── .env.example              Compose용 비밀값 예시 (실제 .env는 Git 제외)
├── config/                   IDE 실행용 로컬 DB 계정 (예시만 커밋)
├── k8s/                      Kubernetes 매니페스트 (kustomize base)
│   ├── 00-namespace.yaml       네임스페이스 kky-board
│   ├── 10-kky-board-db.yaml    MySQL StatefulSet + PVC
│   ├── 20-kky-board-api.yaml   API Deployment + Service
│   ├── db-secret.env.example   DB Secret 예시 (실제 파일은 Git 제외)
│   └── eks/                    EKS 오버레이: ECR 이미지, /api HTTPRoute, 배포 스크립트
├── aws/                      공용 인프라: EKS 클러스터, GatewayClass/Gateway, 생성·삭제 스크립트
├── .vscode/                  VS Code 실행/디버그·태스크
├── kky-board.code-workspace  프론트·백엔드를 한 창에서 여는 워크스페이스
├── DOCKER_K8S.md             Docker / K8s 실행 상세
└── WORK_LOG.md               작업 현황·트러블슈팅·TODO
```

## 빠른 시작 (로컬)
```bash
# 1) 비밀값 파일 만들기 (처음 한 번, 값을 채우세요)
cp .env.example .env
cp config/application.properties.example config/application.properties
cp k8s/db-secret.env.example k8s/db-secret.env

# 2) 백엔드 + DB 실행
docker compose up -d --build
curl http://localhost:8080/api/board

# 3) 프론트는 kky-board-web 레포에서 docker compose up -d --build → http://localhost:3000
```

## API
| Method | Path | 설명 |
|---|---|---|
| GET | `/api/board` | 글 목록 |
| POST | `/api/board` | 글 작성 |
| GET | `/api/board/{no}` | 글 상세 |
| PUT | `/api/board/{no}` | 글 수정 |
| DELETE | `/api/read-board/{no}` | 글 삭제 |

## 세팅 계획 (로드맵)

| 단계 | 내용 | 상태 |
|---|---|---|
| 1 | Docker / Compose로 로컬 실행 (프론트·백엔드·DB 분리) | ✅ 완료 |
| 2 | 비밀값 분리 (`.env`, `*.example`), VS Code 개발 환경 | ✅ 완료 |
| 3 | 로컬 Kubernetes(Docker Desktop)에 배포해 매니페스트 검증 | ⬜ 예정 |
| 4 | 앱 정리: Actuator 헬스체크, 게시판 타입·생성일 버그 수정 | ⬜ 예정 |
| 5 | CI: GitHub Actions로 빌드·테스트 후 이미지를 ECR에 푸시 (커밋 해시 태그) | ⬜ 예정 |
| 6 | AWS EKS Auto Mode + Gateway API(ALB)로 배포 (`aws/`, `k8s/eks/` 작성 완료, 미실행) | ⬜ 예정 |
| 7 | 운영 수준 정리: RDS 분리, Secrets Manager, 도메인+HTTPS(ACM), ArgoCD GitOps | ⬜ 예정 |

**설계 원칙**
- 프론트·백엔드 레포를 분리하고 각자 이미지와 배포 설정을 가진다.
- 같은 코드가 모든 환경에서 돈다: API는 상대경로, 설정은 환경변수로 주입.
- 비밀번호는 Git에 넣지 않는다.
- 공용 인프라(Gateway·클러스터)와 앱 라우트(HTTPRoute)를 분리한다 — 추후 `aws/`는 별도 인프라 레포로 이전.
