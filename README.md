# kkn-board-api

kkn-board 게시판의 **백엔드**입니다. Spring Boot + MySQL로 게시판 CRUD API를 제공하고,
Docker / Kubernetes / AWS EKS로 배포할 수 있게 구성했습니다.

- 프론트엔드 레포: [kkn-board-web (reactcrudpront)](https://github.com/KyunyeonKim/kkn-board-web)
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

## 아키텍처 (구조도)

아래 그림은 이 레포의 실제 설정 파일 기준입니다.

| 상태 표시 | 의미 |
|---|---|
| ✅ | 실제로 띄워서 동작 확인 |
| 📝 | 설정 파일만 작성, 아직 실행 안 함 |

### 1. 전체 그림 — 레포 2개, 실행 환경 3단계

```mermaid
flowchart LR
    subgraph REPO["GitHub 레포"]
        WEB_REPO["kkn-board-web<br/>React + nginx"]
        API_REPO["kkn-board-api<br/>Spring Boot + MySQL<br/>+ 공용 인프라 aws/"]
    end

    subgraph ENV["실행 환경"]
        DEV["① VS Code 개발<br/>npm start + Spring 실행"]
        COMPOSE["② Docker Compose<br/>✅ 동작 확인"]
        K8S["③-a 로컬 Kubernetes<br/>📝"]
        EKS["③-b AWS EKS<br/>📝"]
    end

    WEB_REPO --> DEV
    API_REPO --> DEV
    WEB_REPO --> COMPOSE
    API_REPO --> COMPOSE
    WEB_REPO --> K8S
    API_REPO --> K8S
    WEB_REPO --> EKS
    API_REPO --> EKS
```

같은 코드가 세 환경에서 그대로 돕니다.
- React는 API를 상대경로(`/api/...`)로 호출합니다.
- DB 접속 정보는 환경변수로 주입합니다.

---

### 2. 요청 흐름 (모든 환경 공통)

```mermaid
flowchart LR
    B["브라우저"] --> W["kkn-board-web<br/>React 빌드 + nginx"]
    W -- "/ 화면" --> B
    W -- "/api/*" --> A["kkn-board-api<br/>Spring Boot :8080"]
    A --> D[("kkn-board-db<br/>MySQL 8")]
```

| 환경 | `/api` 를 백엔드로 넘기는 주체 |
|---|---|
| VS Code (`npm start`) | `package.json` 의 `proxy` → `localhost:8080` |
| Docker Compose / 로컬 K8s | nginx `BACKEND_URL` → `http://kkn-board-api:8080` |
| AWS EKS | ALB(Gateway API)의 HTTPRoute가 직접 라우팅 |

---

### 3. 로컬 Docker Compose ✅

두 레포가 각자 compose를 갖고, 공유 네트워크 `kkn-board-net`으로 연결됩니다.

```mermaid
flowchart TB
    U["내 맥 브라우저"]

    subgraph WEB_C["compose: kkn-board-web (프론트 레포)"]
        WEB["kkn-board-web 컨테이너<br/>nginx :80"]
    end

    subgraph API_C["compose: kkn-board-api (백엔드 레포)"]
        API["kkn-board-api 컨테이너<br/>Spring :8080"]
        DB[("kkn-board-db 컨테이너<br/>MySQL :3306")]
        VOL[["볼륨 mysql-data"]]
    end

    ENVF[".env 파일<br/>(Git 제외)"]

    U -- "localhost:3000" --> WEB
    U -. "localhost:8080 직접 호출" .-> API
    U -. "localhost:3307 DB 접속" .-> DB
    WEB -- "kkn-board-net<br/>http://kkn-board-api:8080" --> API
    API -- "jdbc:mysql://kkn-board-db:3306/boarddb" --> DB
    DB --- VOL
    ENVF -. "비밀번호 주입" .-> API
    ENVF -. "비밀번호 주입" .-> DB
```

| 컨테이너 | 이미지 | 맥에서 접속 |
|---|---|---|
| kkn-board-web | `kkn-board-web:1.0` (Node 20 빌드 → nginx 1.27) | http://localhost:3000 |
| kkn-board-api | `kkn-board-api:1.0` (Maven 빌드 → JRE 11) | http://localhost:8080 |
| kkn-board-db | `mysql:8.0` | localhost:3307 |

실행 순서는 백엔드 compose를 먼저 띄워야 합니다. 그래야 네트워크와 `kkn-board-api`가 생깁니다.

---

### 4. 로컬 Kubernetes 📝

`kubectl apply -k k8s/` (두 레포 각각, 백엔드 먼저)

```mermaid
flowchart TB
    U["브라우저<br/>localhost:30080"]

    subgraph NS["namespace: kkn-board"]
        SVC_WEB["Service kkn-board-web<br/>NodePort 30080"]
        DEP_WEB["Deployment kkn-board-web<br/>Pod ×2"]

        SVC_API["Service kkn-board-api<br/>ClusterIP :8080"]
        DEP_API["Deployment kkn-board-api<br/>Pod ×2<br/>initContainer: wait-for-db"]
        CM["ConfigMap kkn-board-api-config<br/>DB 주소"]

        SVC_DB["Service kkn-board-db<br/>headless :3306"]
        STS["StatefulSet kkn-board-db<br/>Pod ×1"]
        PVC[["PVC mysql-data 1Gi"]]
        SEC["Secret kkn-board-db-secret"]
    end

    SECF["k8s/db-secret.env<br/>(Git 제외)"]

    U --> SVC_WEB --> DEP_WEB
    DEP_WEB -- "/api" --> SVC_API --> DEP_API
    DEP_API --> SVC_DB --> STS
    STS --- PVC
    CM -.-> DEP_API
    SEC -.-> DEP_API
    SEC -.-> STS
    SECF -. "kustomize secretGenerator" .-> SEC
```

---

### 5. AWS EKS + Kubernetes Gateway API 📝 (목표 구조)

```mermaid
flowchart TB
    NET["인터넷"]
    DEV["개발자 맥<br/>k8s/eks/deploy.sh"]

    subgraph AWS["AWS 서울 리전 ap-northeast-2"]
        ECR[("ECR<br/>kkn-board-api / kkn-board-web")]
        ALB["ALB (internet-facing)"]
        EBS[("EBS gp3<br/>StorageClass auto-ebs-sc")]

        subgraph EKS["EKS Auto Mode 클러스터 kkn-board"]
            GWC["GatewayClass kkn-board-alb<br/>eks.amazonaws.com/gateway-alb"]
            GW["Gateway kkn-board-gateway<br/>HTTP :80"]
            subgraph NS2["namespace: kkn-board"]
                R_API["HTTPRoute kkn-board-api<br/>PathPrefix /api"]
                R_WEB["HTTPRoute kkn-board-web<br/>PathPrefix /"]
                API2["kkn-board-api Pod ×2"]
                WEB2["kkn-board-web Pod ×2"]
                DB2[("kkn-board-db<br/>MySQL StatefulSet")]
            end
        end
    end

    NET --> ALB
    GWC --> GW
    GW -. "ALB 생성" .-> ALB
    ALB --> R_API --> API2
    ALB --> R_WEB --> WEB2
    API2 --> DB2 --- EBS
    DEV -- "docker buildx push" --> ECR
    ECR -. "이미지 pull" .-> API2
    ECR -. "이미지 pull" .-> WEB2
```

**누가 무엇을 관리하나 (Gateway API 역할 분리)**

| 리소스 | 위치 | 담당 |
|---|---|---|
| EKS 클러스터, GatewayClass, Gateway, StorageClass | `kkn-board-api/aws/` | 공용 인프라 |
| HTTPRoute `/api` + TargetGroupConfiguration | `kkn-board-api/k8s/eks/` | 백엔드 |
| HTTPRoute `/` + TargetGroupConfiguration | `kkn-board-web/k8s/eks/` | 프론트 |

**순서:** `aws/create-cluster.sh` → 백엔드 `k8s/eks/deploy.sh` → 프론트 `k8s/eks/deploy.sh` → 다 쓰면 `aws/delete-cluster.sh`

**요금:** EKS는 켜져 있는 동안 계속 요금이 발생합니다.

---

### 6. 비밀값은 어디에 있나

```mermaid
flowchart LR
    subgraph GIT["GitHub에 올라가는 것"]
        EX1[".env.example"]
        EX2["config/application.properties.example"]
        EX3["k8s/db-secret.env.example"]
    end

    subgraph LOCAL["내 맥에만 있는 것 (.gitignore)"]
        F1[".env"]
        F2["config/application.properties"]
        F3["k8s/db-secret.env"]
    end

    EX1 -. "cp 후 값 채우기" .-> F1
    EX2 -. "cp 후 값 채우기" .-> F2
    EX3 -. "cp 후 값 채우기" .-> F3

    F1 --> C1["Docker Compose<br/>VS Code 실행"]
    F2 --> C2["IDE에서 로컬 MySQL로 실행"]
    F3 --> C3["Kubernetes Secret"]
```


---

### 7. 파일별 책임 — 어떤 파일이 무엇을 담당하나

화살표는 **"이 파일이 저 파일을 불러서 쓴다"**는 뜻입니다.

```mermaid
flowchart LR
    subgraph DEVV["개발 환경 (VS Code)"]
        WS["kkn-board.code-workspace"] --> LJ[".vscode/launch.json<br/>F5 실행 설정"]
        WS --> TJ[".vscode/tasks.json<br/>도커·K8s·EKS 명령 버튼"]
    end

    subgraph APP["앱 + 로컬 Docker"]
        DC["docker-compose.yml<br/>API + DB 컨테이너"] --> DF["Dockerfile<br/>이미지 빌드"]
        DC --> ENV[".env<br/>DB 비밀번호 (Git 제외)"]
        DF --> SRC["src/ + pom.xml<br/>Spring 코드"]
        SRC --> AP["application.properties<br/>기본 설정"]
        AP -. "로컬 실행 시 덮어씀" .-> CFG["config/application.properties<br/>(Git 제외)"]
    end

    subgraph K8SS["k8s/ — 쿠버네티스"]
        KZ["kustomization.yaml<br/>로컬 K8s 진입점"] --> NS["00-namespace.yaml"]
        KZ --> DBY["10-kkn-board-db.yaml<br/>MySQL"]
        KZ --> APIY["20-kkn-board-api.yaml<br/>Spring"]
        KZ --> SECF["db-secret.env<br/>→ Secret 생성 (Git 제외)"]
        EKZ["eks/kustomization.yaml<br/>EKS 진입점"] --> KZ
        EKZ --> HR["eks/httproute.yaml<br/>/api 라우트"]
        EKZ --> TGC["eks/targetgroupconfig.yaml<br/>ALB 헬스체크"]
        DEP["eks/deploy.sh"] --> DF
        DEP --> EKZ
    end

    subgraph AWSS["aws/ — 공용 인프라"]
        CC["create-cluster.sh"] --> EC["eksctl-cluster.yaml<br/>EKS 클러스터"]
        CC --> P1["platform/10-storageclass.yaml<br/>EBS 디스크"]
        CC --> P2["platform/20-gatewayclass.yaml<br/>ALB 컨트롤러 지정"]
        CC --> P3["platform/30-gateway.yaml<br/>ALB 입구"]
        DEL["delete-cluster.sh<br/>전부 삭제"]
    end

    TJ -.-> DC
    TJ -.-> DEP
    TJ -.-> CC
    HR -. "parentRef로 붙음" .-> P3
    DBY -. "PVC가 사용" .-> P1
```

| 파일 | 책임 | 언제 쓰나 |
|---|---|---|
| `Dockerfile` | Spring 코드를 `kkn-board-api` 이미지로 빌드 | Compose, K8s, EKS 전부 |
| `docker-compose.yml` | API + MySQL 컨테이너, 포트(8080/3307), 공유 네트워크 `kkn-board-net` 생성 | 로컬 Docker |
| `.env` / `.env.example` | Compose·VS Code용 DB 비밀번호 / 그 예시 | 로컬 Docker, VS Code |
| `src/main/resources/application.properties` | DB 주소 등 기본 설정. 계정은 비어 있고 환경변수로 주입 | 항상 |
| `config/application.properties` | IDE에서 로컬 MySQL로 실행할 때 계정 | VS Code/IntelliJ |
| `k8s/kustomization.yaml` | 로컬 K8s 묶음: namespace + DB + API + Secret 생성 | `kubectl apply -k k8s/` |
| `k8s/10-kkn-board-db.yaml` | MySQL StatefulSet, headless Service, PVC 1Gi | K8s, EKS |
| `k8s/20-kkn-board-api.yaml` | API Deployment(×2), Service `kkn-board-api:8080`, DB 대기 initContainer | K8s, EKS |
| `k8s/db-secret.env` | Secret `kkn-board-db-secret` 의 원본 값 | K8s, EKS |
| `k8s/eks/kustomization.yaml` | 로컬 설정 + ECR 이미지 + 라우트를 묶은 EKS 버전 | EKS |
| `k8s/eks/httproute.yaml` | Gateway로 들어온 `/api/*` → API Service | EKS |
| `k8s/eks/targetgroupconfig.yaml` | ALB가 Pod IP로 직접 전달, 헬스체크 `/api/board` | EKS |
| `k8s/eks/deploy.sh` | 이미지 빌드 → ECR 푸시 → EKS 적용 | EKS |
| `aws/eksctl-cluster.yaml` | EKS Auto Mode 클러스터 `kkn-board` (서울) | EKS 생성 |
| `aws/platform/20-gatewayclass.yaml` | "Gateway는 EKS Auto Mode ALB로 만든다" | EKS 생성 |
| `aws/platform/30-gateway.yaml` | 인터넷용 ALB 1개 + HTTP:80 리스너 (모든 HTTPRoute가 여기에 붙음) | EKS 생성 |
| `aws/create-cluster.sh` / `delete-cluster.sh` | 클러스터 + Gateway 생성 / 전부 삭제(요금 중지) | EKS |
| `kkn-board.code-workspace`, `.vscode/` | 프론트·백엔드 한 창 열기, F5 실행, 태스크 버튼 | 개발 |
---

## 레포 구조
```
.
├── src/                      Spring Boot 소스 (게시판 API: /api/board)
├── Dockerfile                Maven 빌드 → JRE 11 실행 이미지
├── docker-compose.yml        로컬 실행: MySQL + API
├── .env.example              Compose용 비밀값 예시 (실제 .env는 Git 제외)
├── config/                   IDE 실행용 로컬 DB 계정 (예시만 커밋)
├── k8s/                      Kubernetes 매니페스트 (kustomize base)
│   ├── 00-namespace.yaml       네임스페이스 kkn-board
│   ├── 10-kkn-board-db.yaml    MySQL StatefulSet + PVC
│   ├── 20-kkn-board-api.yaml   API Deployment + Service
│   ├── db-secret.env.example   DB Secret 예시 (실제 파일은 Git 제외)
│   └── eks/                    EKS 오버레이: ECR 이미지, /api HTTPRoute, 배포 스크립트
├── aws/                      공용 인프라: EKS 클러스터, GatewayClass/Gateway, 생성·삭제 스크립트
├── .vscode/                  VS Code 실행/디버그·태스크
├── kkn-board.code-workspace  프론트·백엔드를 한 창에서 여는 워크스페이스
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

# 3) 프론트는 kkn-board-web 레포에서 docker compose up -d --build → http://localhost:3000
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
