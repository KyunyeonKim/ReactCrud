# kkn-board 작업 현황

React(프론트) + Spring Boot(백엔드) 게시판 프로젝트를 Docker / Kubernetes / AWS EKS로 배포할 수 있게 세팅한 기록입니다.
프론트 레포: [kkn-board-web](https://github.com/KyunyeonKim/kkn-board-web) · 백엔드 레포: [kkn-board-api](https://github.com/KyunyeonKim/kkn-board-api)  
(이름 규칙: 김규년 Kim Kyu-nyeon → `kkn`)

마지막 업데이트: 2026-12-01

---

## 1. 전체 구조

```
브라우저
   │
   ▼
kkn-board-web  (React 빌드 + nginx)     ← reactcrudpront
   │  /api/* 요청을 백엔드로 전달
   ▼
kkn-board-api  (Spring Boot :8080)       ← ReactCrud
   │
   ▼
kkn-board-db   (MySQL 8)                 ← ReactCrud
```

- 두 레포는 서로 독립적으로 빌드·배포됩니다. 연결 고리는 이름(`kkn-board-api`, `kkn-board-db`)뿐입니다.
- React는 API를 상대경로(`/api/...`)로 호출 → 개발 서버(proxy) / nginx / Gateway 어디서든 코드 수정 없이 동작합니다.
- DB 접속 정보는 코드에 없고 환경변수·로컬 파일로 주입합니다.

## 2. 완료한 작업

| 단계 | 내용 | 상태 |
|---|---|---|
| Docker | 백엔드/프론트 Dockerfile, docker-compose (MySQL 포함) | ✅ 로컬 실행 확인 |
| 로컬 Kubernetes | kustomize base (`kubectl apply -k k8s/`) | ⬜ 파일만 작성, 미실행 |
| VS Code | 두 레포를 한 창에서 여는 워크스페이스, 실행/디버그·태스크 | ✅ 열림 확인 |
| 비밀값 분리 | 비밀번호를 Git 밖 파일로 분리, `*.example`만 커밋 | ✅ |
| AWS EKS + Gateway API | EKS Auto Mode, ALB Gateway, HTTPRoute, ECR 배포 스크립트 | ⬜ 파일만 작성, 미실행 (요금 발생) |

### 2026-12-01 로컬 Docker 검증 결과
- http://localhost:3000 화면 표시 ✅
- 프론트 → 백엔드 API (`/api/board`) 200 ✅
- 글쓰기 → MySQL 저장 → 목록/상세 표시 ✅
- 새로고침(`/read-board/1` 직접 접속) ✅

## 3. 실행 방법

### 처음 한 번: 비밀값 파일 만들기
```bash
cd ~/ReactCrud
cp .env.example .env                                                     # Docker Compose / VS Code
cp config/application.properties.example config/application.properties   # IDE에서 로컬 MySQL로 실행
cp k8s/db-secret.env.example k8s/db-secret.env                           # Kubernetes
# 각 파일에 비밀번호를 채우세요
```

### Docker Compose (추천)
```bash
cd ~/ReactCrud      && docker compose up -d --build   # DB + 백엔드
cd ~/reactcrudpront && docker compose up -d --build   # 프론트
# → http://localhost:3000
```
끄기: 각 폴더에서 `docker compose down` (DB 데이터까지 지우려면 백엔드에서 `down -v`)

### VS Code
`code ~/ReactCrud/kkn-board.code-workspace` → F5 → "풀스택 실행"
(처음 한 번 Tasks: Run Task → `npm install`)

### 로컬 Kubernetes / AWS EKS
- 로컬: 각 레포 `DOCKER_K8S.md`
- AWS: `ReactCrud/aws/README.md`

## 4. 비밀값 관리 (Git에 올리지 않는 파일)

| 파일 | 용도 |
|---|---|
| `ReactCrud/.env` | Docker Compose, VS Code 실행용 DB 비밀번호 |
| `ReactCrud/config/application.properties` | IDE에서 로컬 MySQL 접속 계정 |
| `ReactCrud/k8s/db-secret.env` | Kubernetes Secret 생성용 |

모두 `.gitignore`에 등록되어 있고, 레포에는 빈 값의 `*.example`만 있습니다.

## 5. 트러블슈팅 기록

| 증상 | 원인 | 해결 |
|---|---|---|
| `Cannot connect to the Docker daemon` | Docker Desktop이 꺼져 있음 | `open -a Docker` 후 고래 아이콘 확인 |
| 화면은 뜨는데 `/api` 502 Bad Gateway | 백엔드가 DB 접속 실패로 종료 (`Access denied for user 'board'`) | MySQL은 볼륨 최초 생성 때만 비밀번호를 설정함 → 예전 비밀번호가 남아 있었음. `docker compose down -v` 로 Docker DB를 초기화 후 재실행 |
| 백엔드 재생성 후 프론트만 502 | nginx가 시작할 때 백엔드 IP를 기억함 | 프론트도 `docker compose up -d` 로 재시작 |

## 6. 남은 일 (TODO)

**바로 할 수 있는 것**
- [ ] 앱 버그: 글쓰기 시 게시판 종류 기본값이 저장되지 않음 (상세 화면 "타입 미지정")
- [ ] 앱 버그: 상세 화면 생성일/수정일 컬럼이 엔티티에 없음
- [ ] Spring Actuator 헬스체크 추가 (지금은 `/api/board` 를 헬스체크로 사용)
- [ ] 로컬 Kubernetes(Docker Desktop) 실제 배포 확인

**실서비스로 갈 때**
- [ ] DB를 Amazon RDS로 분리
- [ ] 비밀값을 AWS Secrets Manager + External Secrets로 관리
- [ ] GitHub Actions → ECR(커밋 해시 태그) → ArgoCD 자동 배포
- [ ] 도메인 + ACM 인증서로 HTTPS
- [ ] 공용 인프라(`aws/`)를 별도 인프라 레포로 분리

**보안 참고**
- 예전 커밋(`main` 기록)의 `application.properties`에 로컬 MySQL 계정(root)이 남아 있습니다.
  현재 파일에서는 제거했지만 기록에는 남아 있으므로 로컬 MySQL root 비밀번호를 바꾸는 것을 권장합니다.
