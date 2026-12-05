<div align="center">

# 🗂️ kkn-board-api

**kkn-board 게시판의 백엔드** · Spring Boot + MyBatis + MySQL 게시판 CRUD API

![Java](https://img.shields.io/badge/Java-11-007396?logo=openjdk&logoColor=white)
![Spring Boot](https://img.shields.io/badge/Spring_Boot-2.7-6DB33F?logo=springboot&logoColor=white)
![MyBatis](https://img.shields.io/badge/MyBatis-2.3-DC382D)
![MySQL](https://img.shields.io/badge/MySQL-8-4479A1?logo=mysql&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-Compose-2496ED?logo=docker&logoColor=white)
![Kubernetes](https://img.shields.io/badge/Kubernetes-kustomize-326CE5?logo=kubernetes&logoColor=white)
![AWS](https://img.shields.io/badge/AWS-EKS_·_RDS_·_CloudFront-FF9900?logo=amazonwebservices&logoColor=white)
![Terraform](https://img.shields.io/badge/Terraform-IaC-844FBA?logo=terraform&logoColor=white)
![ArgoCD](https://img.shields.io/badge/ArgoCD-GitOps-EF7B4D?logo=argo&logoColor=white)

[프론트 레포 kkn-board-web](https://github.com/KyunyeonKim/kkn-board-web) · [작업 기록 WORK_LOG](WORK_LOG.md) · [📚 공부 자료](docs/STUDY.md) · [🚀 배포 가이드](docs/DEPLOY_GUIDE.md)

</div>

---

## 📑 목차
1. [한눈에 보기](#-한눈에-보기)
2. [환경별 구조](#-환경별-구조)
3. [파일별 책임](#-파일별-책임)
4. [운영 인프라 (AWS)](#-운영-인프라-aws)
5. [도메인별 스키마 (멀티테넌트)](#-도메인별-스키마-멀티테넌트)
6. [API](#-api)
7. [세팅 계획](#-세팅-계획)

---

## 👀 한눈에 보기

```mermaid
flowchart LR
    U(["🌐 사용자"]) --> IN["🚪 입구<br/>로컬: npm start 개발 서버<br/>AWS: CloudFront"]
    IN -- "/ 화면" --> WEB["⚛️ React 빌드 파일<br/>로컬: 개발 서버 · AWS: S3"]
    IN -- "/api/*" --> API["🍃 kkn-board-api<br/>Spring Boot"]
    API --> DB[("🐬 kkn-board-db<br/>MySQL")]

    classDef web fill:#E6F1FB,stroke:#185FA5,color:#0C447C
    classDef api fill:#E1F5EE,stroke:#0F6E56,color:#085041
    classDef db fill:#FAEEDA,stroke:#854F0B,color:#633806
    classDef aws fill:#F1EFE8,stroke:#5F5E5A,color:#2C2C2A
    classDef secret fill:#FCEBEB,stroke:#A32D2D,color:#791F1F
    class WEB web
    class API api
    class DB db
    class IN,U aws
```

| 실행 환경 | 화면 | `/api` 를 Spring으로 넘기는 것 | 상태 |
|---|---|---|---|
| 💻 로컬 개발 | `npm start` 개발 서버 | 개발 서버 proxy → `localhost:8080` | ✅ Spring·DB는 Docker로 확인 |
| ☸️ 로컬 Kubernetes | `npm start` 개발 서버 | proxy → `kubectl port-forward` 8080 | 📝 파일만 작성 |
| ☁️ 운영 AWS | **S3 + CloudFront** | CloudFront → **내부 ALB (Gateway API)** → EKS, DB는 RDS | 📝 파일만 작성 |

> 💡 **nginx를 쓰지 않습니다.** 화면 파일은 개발 서버(로컬) 또는 S3(AWS)가 내려주고, 경로 나누기는 개발 서버 proxy(로컬) 또는 CloudFront + Gateway(AWS)가 합니다.
> React는 API를 상대경로(`/api`)로 부르고 DB 정보는 환경변수로 주입 → **환경이 바뀌어도 코드는 그대로**

---

## 🏗️ 환경별 구조

### 💻 로컬 개발 ✅

```mermaid
flowchart LR
    U(["💻 localhost:3000"]) --> DEV["⚛️ npm start<br/>React 개발 서버<br/>kkn-board-web 레포"]
    DEV -- "proxy /api" --> API["🍃 kkn-board-api<br/>Spring · :8080"]
    API --> DB[("🐬 kkn-board-db<br/>MySQL · :3307")]
    ENV{"🔒 .env<br/>비밀번호"} -.-> API
    ENV -.-> DB

    subgraph DC["🐳 이 레포 docker compose"]
        API
        DB
    end

    classDef web fill:#E6F1FB,stroke:#185FA5,color:#0C447C
    classDef api fill:#E1F5EE,stroke:#0F6E56,color:#085041
    classDef db fill:#FAEEDA,stroke:#854F0B,color:#633806
    classDef aws fill:#F1EFE8,stroke:#5F5E5A,color:#2C2C2A
    classDef secret fill:#FCEBEB,stroke:#A32D2D,color:#791F1F
    class DEV web
    class API api
    class DB db
    class ENV secret
    class U aws
```

| 구성 | 실행 | 접속 |
|---|---|---|
| ⚛️ React 개발 서버 | 프론트 레포에서 `npm start` | http://localhost:3000 |
| 🍃 kkn-board-api | 이 레포 `docker compose up -d --build` | http://localhost:8080 |
| 🐬 kkn-board-db | 위와 같이 실행됨 | localhost:3307 |

### ☸️ 로컬 Kubernetes 📝

```mermaid
flowchart LR
    DEV(["⚛️ npm start<br/>localhost:3000"]) -- "proxy /api" --> PF["kubectl port-forward<br/>localhost:8080"]

    subgraph NS["namespace: kkn-board"]
        API["🍃 kkn-board-api<br/>Pod ×2"]
        DB[("🐬 kkn-board-db<br/>StatefulSet · PVC 1Gi")]
        SEC{"🔒 Secret<br/>kkn-board-db-secret"}
    end

    PF --> API --> DB
    SEC -.-> API
    SEC -.-> DB

    classDef web fill:#E6F1FB,stroke:#185FA5,color:#0C447C
    classDef api fill:#E1F5EE,stroke:#0F6E56,color:#085041
    classDef db fill:#FAEEDA,stroke:#854F0B,color:#633806
    classDef aws fill:#F1EFE8,stroke:#5F5E5A,color:#2C2C2A
    classDef secret fill:#FCEBEB,stroke:#A32D2D,color:#791F1F
    class DEV web
    class API api
    class DB db
    class SEC secret
    class PF aws
```

```bash
kubectl apply -k k8s/
kubectl -n kkn-board port-forward svc/kkn-board-api 8080:8080   # 그다음 프론트에서 npm start
```

### ☁️ 운영 (AWS) 📝 — 자세한 내용은 [운영 인프라](#-운영-인프라-aws)

```mermaid
flowchart LR
    U(["🌐 사용자"]) --> CF["🌍 CloudFront + WAF<br/>도메인 · HTTPS"]
    CF -- "/*" --> S3[("🪣 S3<br/>React 빌드")]
    CF -- "/api/* · VPC origin" --> ALB["🚪 내부 ALB<br/>Gateway API"]
    subgraph VPC["🔒 VPC · 2개 AZ · private subnet"]
        ALB --> API["🍃 kkn-board-api<br/>Pod 2~6 · HPA"]
        API --> RDS[("🐬 RDS MySQL<br/>Multi-AZ")]
    end
    SM{"🔐 Secrets Manager"} -. "External Secrets" .-> API

    classDef web fill:#E6F1FB,stroke:#185FA5,color:#0C447C
    classDef api fill:#E1F5EE,stroke:#0F6E56,color:#085041
    classDef db fill:#FAEEDA,stroke:#854F0B,color:#633806
    classDef aws fill:#F1EFE8,stroke:#5F5E5A,color:#2C2C2A
    classDef secret fill:#FCEBEB,stroke:#A32D2D,color:#791F1F
    class S3 web
    class API api
    class RDS db
    class CF,ALB,U aws
    class SM secret
```

---

## 📂 파일별 책임

화살표 = **"이 파일이 저 파일을 불러서 쓴다"**

### ① 로컬 실행

```mermaid
flowchart LR
    DC["docker-compose.yml"] --> DF["Dockerfile"] --> SRC["src/ · pom.xml"] --> AP["application.properties"]
    SRC --> WC["config/WebConfig.java<br/>CORS 허용 주소"]
    WC --> AP
    DC --> ENV{{".env 🔒"}}
    AP -. "IDE 실행 시" .-> CFG{{"config/application.properties 🔒"}}

    classDef secret fill:#FCEBEB,stroke:#A32D2D,color:#791F1F
    classDef file fill:#E1F5EE,stroke:#0F6E56,color:#085041
    class ENV,CFG secret
    class DC,DF,SRC,AP,WC file
```

### ② 쿠버네티스

```mermaid
flowchart LR
    DEP["eks/deploy.sh"] --> EKZ["eks/kustomization.yaml<br/>EKS용"]
    EKZ --> KZ["kustomization.yaml<br/>로컬용"]
    EKZ --> HR["eks/httproute.yaml"]
    EKZ --> TGC["eks/targetgroupconfig.yaml"]
    KZ --> NS["00-namespace.yaml"]
    KZ --> DBY["10-kkn-board-db.yaml"]
    KZ --> APIY["20-kkn-board-api.yaml"]
    KZ --> SECF{{"db-secret.env 🔒"}}

    classDef secret fill:#FCEBEB,stroke:#A32D2D,color:#791F1F
    classDef k8s fill:#E6F1FB,stroke:#185FA5,color:#0C447C
    class SECF secret
    class DEP,EKZ,KZ,HR,TGC,NS,DBY,APIY k8s
```

### ③ 운영 인프라 · 배포

```mermaid
flowchart LR
    subgraph TFG["infra/terraform — AWS 리소스"]
        TF["*.tf"] --> NET["vpc.tf · eks.tf"]
        TF --> DATA["rds.tf · secrets.tf · ecr.tf"]
        TF --> EDGE["frontend.tf · waf.tf"]
        TF --> SEC["github-oidc.tf · addons.tf"]
    end
    subgraph K8G["클러스터 안"]
        BS["infra/scripts/bootstrap.sh"] --> PLAT["infra/k8s-platform/<br/>Gateway · SecretStore"]
        BS --> ARGO["infra/argocd/<br/>ApplicationSet"]
        ARGO -- "자동 배포" --> PROD["deploy/<br/>차트 1개 + tenants/*.yaml"]
    end
    subgraph CIG[".github/workflows"]
        CI["ci.yml<br/>테스트"]
        CDY["cd.yml<br/>ECR 푸시 · 태그 갱신"] -- "커밋" --> PROD
    end

    classDef web fill:#E6F1FB,stroke:#185FA5,color:#0C447C
    classDef api fill:#E1F5EE,stroke:#0F6E56,color:#085041
    classDef db fill:#FAEEDA,stroke:#854F0B,color:#633806
    classDef aws fill:#F1EFE8,stroke:#5F5E5A,color:#2C2C2A
    classDef secret fill:#FCEBEB,stroke:#A32D2D,color:#791F1F
    class TF,NET,DATA,EDGE,SEC aws
    class BS,PLAT,ARGO,PROD api
    class CI,CDY web
```

<details>
<summary><b>📋 파일별 상세 표 펼치기</b></summary>

| 파일 | 책임 | 언제 |
|---|---|---|
| `Dockerfile` | Spring 코드를 `kkn-board-api` 이미지로 빌드 | Compose · K8s · EKS |
| `docker-compose.yml` | API + MySQL 컨테이너, 포트 8080/3307 | 로컬 |
| `.env` · `.env.example` | Compose · VS Code용 DB 비밀번호 / 예시 | 로컬 |
| `application.properties` | 기본 설정 · Flyway · Actuator 프로브 · graceful shutdown · CORS (계정은 환경변수로 주입) | 항상 |
| `config/WebConfig.java` | `/api/**` CORS 허용: `localhost:3000`, `*.cloudfront.net` (`CORS_ALLOWED_ORIGINS`로 변경) | 항상 |
| `config/application.properties` | IDE에서 로컬 MySQL 접속 계정 | VS Code · IntelliJ |
| `k8s/kustomization.yaml` | namespace + DB + API + Secret 묶음 | 로컬 K8s |
| `k8s/10-kkn-board-db.yaml` | (로컬 K8s) MySQL StatefulSet · PVC | 로컬 K8s |
| `k8s/20-kkn-board-api.yaml` | (로컬 K8s) API Deployment · Actuator 프로브 · DB 대기 initContainer | 로컬 K8s |
| `k8s/db-secret.env` | (로컬 K8s) Secret 원본 값 | 로컬 K8s |
| `deploy/chart/` | 운영 Helm 차트 **1개**: Deployment · Service · HPA · PDB · HTTPRoute · TargetGroupConfiguration · 전용 NodePool | 운영 (ArgoCD) |
| `deploy/tenants/*.yaml` | 테넌트(스키마)별 값: 도메인 · 스키마 · Pod 수 · 전용 노드 여부. **파일 1개 = 테넌트 1개** | 운영 (ArgoCD) |
| `deploy/values-prod.yaml` | 전 테넌트 공통 이미지 태그 (cd.yml이 갱신) | 운영 |
| `deploy/shared/` | 공용 DB 접속 Secret (ExternalSecret) | 운영 (ArgoCD) |
| `src/main/resources/db/migration/` | Flyway DB 스키마 (`V1__create_board.sql`) | 항상 |
| `infra/terraform/` | AWS 전체 (VPC · EKS · RDS · ECR · Secrets · CloudFront · WAF · OIDC · 알람) | 운영 구축 |
| `infra/k8s-platform/` | GatewayClass · 내부 ALB Gateway · ClusterSecretStore | 운영 구축 |
| `infra/argocd/` | ArgoCD: 공용 Application + 테넌트별 ApplicationSet | 운영 구축 |
| `infra/scripts/bootstrap.sh` · `teardown.sh` | 클러스터 초기 설정 + CloudFront `/api` 연결 / 전체 삭제 | 운영 구축 · 정리 |
| `.github/workflows/ci.yml` · `cd.yml` | 테스트 / 이미지 빌드 → ECR → `deploy/` 태그 갱신 | PR · main 푸시 |
| `kkn-board.code-workspace` · `.vscode/` | 두 레포 한 창 열기 · F5로 Spring + `npm start` 동시 실행 · 태스크 버튼 | 개발 |

</details>

> 🔒 표시 파일은 **Git에 올라가지 않습니다.** 레포에는 값이 빈 `*.example`만 있어요.

---

## ☁️ 운영 인프라 (AWS)

> 📝 **설정 파일만 작성된 상태**입니다. `terraform plan`으로 검증 후 적용하세요. 켜 두면 요금이 발생합니다.

### 구성 요소

| 계층 | 구성 | 왜 이렇게 |
|---|---|---|
| 🌍 입구 | Route 53 · CloudFront · **WAF** · ACM | 도메인 · HTTPS · 공격/봇 차단 · 요청 수 제한 |
| ⚛️ 화면 | **S3** (비공개, OAC) | 서버 없음, CloudFront만 읽을 수 있음, 버전 관리로 롤백 |
| 🚪 API 입구 | **내부 ALB** (Gateway API) + CloudFront **VPC origin** | ALB가 인터넷에 안 보임 → API 직접 공격 불가 |
| 🍃 앱 | **EKS Auto Mode**, Pod 2~6 (HPA), PDB, AZ 분산, 노드 분산(안티 어피니티) | 트래픽 따라 확장, 업데이트·장애 중에도 무중단 |
| 🐬 DB | **RDS MySQL Multi-AZ**, 백업 7일, 암호화 | 자동 백업·복구, AZ 장애 시 자동 전환 |
| 🔐 비밀 | **Secrets Manager** → External Secrets | 비밀번호가 Git · 코드 · Terraform state 어디에도 없음 |
| 🚀 배포 | GitHub Actions(**OIDC**) → ECR → **ArgoCD** | 액세스 키 없음, Git = 운영 상태, Git으로 롤백 |
| 📈 관측 | CloudWatch Container Insights · RDS 알람 → 이메일 | 사용자보다 먼저 장애 인지 |

### 배포 흐름

```mermaid
flowchart LR
    DEV(["💻 개발자"]) -- "PR · merge" --> GH["GitHub main"]
    GH --> CI["ci.yml<br/>테스트"]
    GH --> CDY["cd.yml<br/>이미지 빌드"]
    CDY -- "OIDC · 임시 권한" --> ECR[("📦 ECR<br/>커밋 해시 태그")]
    CDY -- "deploy/values-prod.yaml 태그 커밋" --> GH
    ARGO["🐙 ArgoCD"] -- "Git 감시" --> GH
    ARGO -- "자동 반영" --> EKS["☁️ EKS"]
    ECR -. "pull" .-> EKS

    classDef web fill:#E6F1FB,stroke:#185FA5,color:#0C447C
    classDef api fill:#E1F5EE,stroke:#0F6E56,color:#085041
    classDef db fill:#FAEEDA,stroke:#854F0B,color:#633806
    classDef aws fill:#F1EFE8,stroke:#5F5E5A,color:#2C2C2A
    classDef secret fill:#FCEBEB,stroke:#A32D2D,color:#791F1F
    class GH,CI,CDY web
    class ARGO,EKS api
    class ECR,DEV aws
```

### 🔐 비밀번호 · AWS 키는 어디에?

| 비밀 | 어디에 있나 | 누가 쓰나 | Git에? |
|---|---|---|:---:|
| 운영 DB 비밀번호 | Terraform이 **임시(ephemeral)로 생성** → RDS와 **Secrets Manager** `kkn-board/prod/rds-master`에만 저장 (write-only라 state에도 없음) | External Secrets가 K8s Secret으로 동기화 → Spring 환경변수 | ❌ |
| 운영 DB 접속 URL | Secrets Manager `kkn-board/prod/app` | 위와 같음 | ❌ |
| GitHub Actions → AWS | **키 없음.** OIDC로 실행할 때마다 임시 자격증명 발급, `main` 브랜치만 허용, 권한 최소화 (ECR 푸시 / S3·CloudFront만) | cd.yml · deploy.yml | ❌ (Role ARN만 레포 Variables) |
| 클러스터 → AWS | **키 없음.** EKS Pod Identity (External Secrets · CloudWatch) | 각 서비스어카운트 | ❌ |
| 내 맥 → AWS | `aws configure sso` 또는 `aws configure` (내 맥 `~/.aws`) | terraform · kubectl | ❌ |
| 로컬 개발 DB 비밀번호 | `.env` · `config/application.properties` · `k8s/db-secret.env` | Docker · IDE · 로컬 K8s | ❌ (`*.example`만) |
| CI 테스트 DB | 일회용 MySQL 컨테이너, 비밀번호 없음 | ci.yml | ❌ |

> 비밀번호 교체: `db_password_version` 을 1 올리고 `terraform apply` → RDS·Secrets Manager 갱신 → External Secrets가 1시간 안에 반영 (즉시 반영은 Pod 재시작)

### 구축 순서

```bash
# 0) 준비: terraform 1.11+, aws CLI(로그인), kubectl
cd infra/terraform
cp terraform.tfvars.example terraform.tfvars     # 값 수정 (Git 제외)
terraform init && terraform plan                  # 무엇이 만들어지는지 확인
terraform apply                                   # 1차: VPC · EKS · RDS · ECR · S3/CloudFront · ArgoCD …

# 1) 클러스터 초기 설정 + CloudFront /api 연결 (2차 apply 포함)
../scripts/bootstrap.sh

# 2) 출력된 github_variables 를 각 GitHub 레포 Settings → Variables 에 등록
# 3) main 에 푸시 → cd.yml 이 이미지 푸시 + deploy/values-prod.yaml 갱신 → ArgoCD 자동 배포
```

### 어느 파일에 무엇이 세팅됐나

| 세팅 | 파일 |
|---|---|
| VPC · 서브넷(public/private/DB) · AZ별 NAT | `infra/terraform/vpc.tf` |
| EKS Auto Mode · metrics-server | `infra/terraform/eks.tf` |
| RDS Multi-AZ · 백업 · 보안그룹 · 비밀번호 생성 | `infra/terraform/rds.tf` |
| Secrets Manager (DB 계정 · URL) | `infra/terraform/secrets.tf` |
| ECR (불변 태그 · 취약점 스캔 · 30개 보관) | `infra/terraform/ecr.tf` |
| S3 · CloudFront · VPC origin · 도메인/인증서 | `infra/terraform/frontend.tf` |
| WAF (관리형 규칙 · IP당 요청 제한) | `infra/terraform/waf.tf` |
| GitHub OIDC 역할 (백엔드 · 프론트) | `infra/terraform/github-oidc.tf` |
| External Secrets · ArgoCD · CloudWatch (Pod Identity) | `infra/terraform/addons.tf` |
| RDS 알람 → SNS → 이메일 | `infra/terraform/monitoring.tf` |
| 내부 ALB Gateway · SecretStore | `infra/k8s-platform/*.yaml` |
| ArgoCD 앱 | `infra/argocd/kkn-board-api-prod.yaml` |
| 운영 Pod · HPA · PDB · AZ 분산 · 안티 어피니티 · arm64 선호 · 읽기 전용 파일시스템(emptyDir /tmp) · 라우트 · ExternalSecret | `deploy/chart/templates/*.yaml` |
| Actuator 프로브 · graceful shutdown · Flyway | `pom.xml` · `application.properties` · `db/migration/` |
| non-root 실행 | `Dockerfile` |
| CI / CD | `.github/workflows/ci.yml` · `cd.yml` |

### 💰 비용 감각 (서울 리전, 대략)
EKS 클러스터 · Auto Mode 노드 · NAT Gateway 2개 · RDS Multi-AZ · ALB · CloudFront/WAF → **월 수십만 원 수준**.
공부용이면 `db_multi_az = false`, 안 쓸 때 `terraform destroy` (RDS는 `db_deletion_protection = false` 후).

---

## 🏢 도메인별 스키마 (멀티테넌트)

접속한 **도메인(호스트)마다 다른 DB 스키마**를 씁니다. 코드·서버는 하나, 데이터는 도메인별로 분리됩니다.

```mermaid
flowchart LR
    A(["a.board.com"]) --> CF["CloudFront<br/>Host 그대로 전달"]
    B(["b.board.com"]) --> CF
    CF --> API["🍃 kkn-board-api<br/>TenantFilter: Host → 스키마"]
    API -- "a.board.com" --> SA[("board_a")]
    API -- "b.board.com" --> SB[("board_b")]
    API -- "그 외 / 매핑 없음" --> SD[("기본 스키마<br/>boarddb")]

    classDef web fill:#E6F1FB,stroke:#185FA5,color:#0C447C
    classDef api fill:#E1F5EE,stroke:#0F6E56,color:#085041
    classDef db fill:#FAEEDA,stroke:#854F0B,color:#633806
    classDef aws fill:#F1EFE8,stroke:#5F5E5A,color:#2C2C2A
    class API api
    class SA,SB,SD db
    class CF,A,B aws
```

**동작 순서**
1. `TenantFilter`가 `/api/*` 요청의 Host를 보고 스키마를 정함 (`TENANT_MAPPING`)
2. `TenantAwareDataSource`: 커넥션을 꺼낼 때 그 스키마로 전환 (`setCatalog`) — 커넥션 풀은 하나, MyBatis SQL은 스키마 없이 `FROM board`
3. 앱이 켜질 때 `TenantFlywayMigrator`가 **스키마마다** `db/migration` 적용 → 스키마·테이블 자동 생성
4. `/actuator` 헬스체크는 테넌트와 무관

**설정 (환경변수)**

| 변수 | 의미 | 로컬 | 운영 |
|---|---|---|---|
| `TENANT_MAPPING` | `도메인=스키마` 목록, `default` = 기본 스키마, **비우면 단일 스키마** | `localhost=default,a.localhost=board_a,b.localhost=board_b` | `deploy/tenants/<테넌트>.yaml` |
| `TENANT_FALLBACK_TO_DEFAULT` | 모르는 도메인 → 기본 스키마(`true`) / 404(`false`) | `true` | `false` |
| `TENANT_TRUST_FORWARDED_HOST` | `X-Forwarded-Host` 믿기 (개발 서버 프록시용) | `true` | `false` |

**운영 배포 구조 — 차트 1개, 테넌트별 Pod·노드**

```mermaid
flowchart LR
    CF["CloudFront<br/>Host 유지"] --> ALB["내부 ALB<br/>HTTPRoute hostnames"]
    ALB -- "a.board.example.com" --> PA["kkn-board-api-a<br/>Pod 2~10"]
    ALB -- "그 외 도메인" --> PM["kkn-board-api-main<br/>Pod 2~6"]
    PA --> NA["NodePool a<br/>a 전용 노드"]
    PM --> NG["general-purpose<br/>공용 노드"]
    PA --> SA[("RDS · board_a")]
    PM --> SM[("RDS · boarddb")]
```

- **차트(`deploy/chart`)·이미지는 하나** → 머지 한 번으로 모든 테넌트가 같은 버전으로 배포
- ArgoCD **ApplicationSet**이 `deploy/tenants/*.yaml` 파일마다 Application을 만듦 → 테넌트마다 Deployment·HPA·PDB·HTTPRoute가 따로
- `nodePool.enabled: true` 인 테넌트는 **전용 NodePool**(테인트 + nodeSelector)에만 뜸 → 그 테넌트 트래픽이 늘면 HPA가 Pod를, Auto Mode가 그 테넌트 노드만 늘림. 다른 테넌트는 영향 없음
- 각 Pod는 `TENANT_MAPPING` 에 **자기 도메인 하나만** 가져서 다른 테넌트 요청은 404

**테넌트 추가 (운영)**
1. `deploy/tenants/a.yaml.example` 을 복사해 `deploy/tenants/c.yaml` 생성 (`tenant: c`, `schema: board_c`, `host: c.board.example.com`)
2. `infra/terraform/terraform.tfvars` 의 `domain_names` 에 `c.board.example.com` 추가 → `terraform apply` (인증서·DNS·CloudFront)
3. main 머지 → ArgoCD가 `kkn-board-api-c` 생성 → 앱이 켜지며 `board_c` 스키마 자동 생성

**로컬에서 확인**
```bash
docker compose down -v && docker compose up -d --build   # 처음 한 번: 테넌트 스키마 권한 스크립트 실행을 위해 DB 초기화
curl -H "Host: a.localhost" localhost:8080/api/board     # board_a
curl -H "Host: b.localhost" localhost:8080/api/board     # board_b
curl localhost:8080/api/board                            # 기본 스키마 (boarddb)
```

| 파일 | 역할 |
|---|---|
| `tenant/TenantRegistry.java` | `TENANT_MAPPING` 파싱, 호스트 → 스키마, 스키마 이름 검증 |
| `tenant/TenantFilter.java` | `/api/*` 요청마다 테넌트 결정, 모르는 도메인 404 |
| `tenant/TenantContext.java` | 요청 처리 중 테넌트 보관 (ThreadLocal) |
| `tenant/TenantAwareDataSource.java` · `TenancyConfig.java` | 커넥션 풀(HikariCP)을 감싸 요청마다 스키마 전환 |
| `tenant/TenantFlywayMigrator.java` | 스키마별 Flyway 마이그레이션 |
| `k8s/initdb/01-grant-tenant-schemas.sh` | 로컬 MySQL: 앱 계정에 `board_*` 스키마 권한 (Docker·로컬 K8s 공용) |
| `deploy/tenants/<테넌트>.yaml` · `deploy/chart/` · `infra/argocd/kkn-board-tenants.yaml` | 운영: 테넌트별 Deployment·노드풀 |
| `infra/terraform/frontend.tf` | 여러 도메인(`domain_names`) · 인증서 SAN · `/api` Host 전달(AllViewer) |

> ⚠️ **도메인별 스키마는 데이터 분리이지 인증이 아닙니다.** 로그인·권한 기능을 붙일 때도 테넌트별로 확인해야 합니다.
> 스키마 이름은 `board_` 로 시작하게 하세요 (로컬 MySQL 권한 규칙). 운영 RDS는 관리 계정이라 제한 없음.

---

## 🔌 API

| Method | Path | 설명 |
|:---:|---|---|
| `GET` | `/api/board` | 글 목록 |
| `POST` | `/api/board` | 글 작성 |
| `GET` | `/api/board/{no}` | 글 상세 |
| `PUT` | `/api/board/{no}` | 글 수정 |
| `DELETE` | `/api/read-board/{no}` | 글 삭제 |

---

## 🗺️ 세팅 계획

- [x] **1단계** Docker / Compose로 로컬 실행 (프론트 · 백엔드 · DB 분리)
- [x] **1-1단계** nginx 제거: 로컬은 개발 서버 proxy, AWS는 S3 + CloudFront + Gateway API
- [x] **2단계** 비밀값 분리 (`.env`, `*.example`) · VS Code 개발 환경
- [ ] **3단계** 로컬 Kubernetes(Docker Desktop)에 배포해 매니페스트 검증
- [x] **4단계** 앱 운영 준비: Actuator 헬스체크 · Flyway · graceful shutdown · non-root *(코드 반영, 실행 확인 필요)*
- [x] **5단계** CI/CD: GitHub Actions(OIDC) → ECR → ArgoCD GitOps *(파일 작성)*
- [x] **6단계** 운영 인프라 Terraform: VPC · EKS · RDS · Secrets Manager · CloudFront · WAF · 알람 *(파일 작성)*
- [x] **6-1단계** 도메인별 DB 스키마 (멀티테넌트): Host → 스키마, 스키마별 Flyway, CloudFront 다중 도메인 *(코드 반영, 실행 확인 필요)*
- [ ] **7단계** 실제 구축: `terraform plan/apply` → `bootstrap.sh` → GitHub Variables 등록
- [ ] **8단계** 인프라 코드를 별도 레포로 분리 · dev/prod 환경 분리 · 게시판 버그 수정

**설계 원칙**
- 🧩 프론트 · 백엔드 레포 분리, 각자 이미지와 배포 설정 보유
- 🔁 같은 코드가 모든 환경에서 동작 (상대경로 API · 환경변수 설정)
- 🔒 비밀번호는 Git에 넣지 않음
- 🏢 공용 인프라(Gateway · 클러스터)와 앱 라우트(HTTPRoute) 분리
- 🔐 비밀번호는 Secrets Manager, AWS 접근은 OIDC·Pod Identity (액세스 키 없음)
- 🪶 화면은 정적 파일로만 배포 (서버 없음: S3 + CloudFront), 경로 나누기는 CloudFront · Gateway가 담당
