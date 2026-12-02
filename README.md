<div align="center">

# 🗂️ kkn-board-api

**kkn-board 게시판의 백엔드** · Spring Boot + MySQL 게시판 CRUD API

![Java](https://img.shields.io/badge/Java-11-007396?logo=openjdk&logoColor=white)
![Spring Boot](https://img.shields.io/badge/Spring_Boot-2.7-6DB33F?logo=springboot&logoColor=white)
![MySQL](https://img.shields.io/badge/MySQL-8-4479A1?logo=mysql&logoColor=white)
![Docker](https://img.shields.io/badge/Docker-Compose-2496ED?logo=docker&logoColor=white)
![Kubernetes](https://img.shields.io/badge/Kubernetes-kustomize-326CE5?logo=kubernetes&logoColor=white)
![AWS](https://img.shields.io/badge/AWS-EKS_·_Gateway_API_·_CloudFront-FF9900?logo=amazonwebservices&logoColor=white)

[프론트 레포 kkn-board-web](https://github.com/KyunyeonKim/kkn-board-web) · [작업 기록 WORK_LOG](WORK_LOG.md)

</div>

---

## 📑 목차
1. [한눈에 보기](#-한눈에-보기)
2. [환경별 구조](#-환경별-구조)
3. [파일별 책임](#-파일별-책임)
4. [빠른 시작](#-빠른-시작)
5. [API](#-api)
6. [세팅 계획](#-세팅-계획)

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
| ☁️ AWS | **S3 + CloudFront** | CloudFront → **ALB (Kubernetes Gateway API)** | 📝 파일만 작성 |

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

### ☁️ AWS — CloudFront + S3 + EKS Gateway API 📝

```mermaid
flowchart LR
    NET(["🌐 인터넷"]) --> CF["🌍 CloudFront<br/>https://xxxx.cloudfront.net"]
    CF -- "/*" --> S3[("🪣 S3<br/>React 빌드 파일")]
    CF -- "/api/*" --> ALB["🚪 ALB<br/>Gateway: kkn-board-gateway"]

    subgraph EKS["☁️ EKS Auto Mode · 서울 리전"]
        API["🍃 kkn-board-api<br/>Pod ×2"]
        DB[("🐬 kkn-board-db<br/>MySQL")]
    end

    ALB -- "HTTPRoute /api" --> API
    API --> DB
    DB --- EBS[("💾 EBS gp3")]
    MAC(["💻 deploy.sh"]) -- "push" --> ECR[("📦 ECR")]
    ECR -. "pull" .-> API

    classDef web fill:#E6F1FB,stroke:#185FA5,color:#0C447C
    classDef api fill:#E1F5EE,stroke:#0F6E56,color:#085041
    classDef db fill:#FAEEDA,stroke:#854F0B,color:#633806
    classDef aws fill:#F1EFE8,stroke:#5F5E5A,color:#2C2C2A
    classDef secret fill:#FCEBEB,stroke:#A32D2D,color:#791F1F
    class S3 web
    class API api
    class DB db
    class CF,ALB,EBS,ECR,NET,MAC aws
```

**누가 무엇을 관리하나**

| 리소스 | 위치 | 담당 |
|---|---|---|
| EKS 클러스터 · GatewayClass · Gateway(ALB) | `aws/` (이 레포) | 🏢 공용 인프라 |
| HTTPRoute `/api` → Spring | `k8s/eks/` (이 레포) | 🍃 백엔드 |
| S3 · CloudFront (`/*` → S3, `/api/*` → ALB) | `kkn-board-web/aws/` | ⚛️ 프론트 |

**순서:** `aws/create-cluster.sh` → `k8s/eks/deploy.sh` → 프론트 `aws/create-frontend.sh` → 프론트 `aws/deploy.sh`

> ⚠️ EKS · CloudFront는 켜져 있는 동안 요금이 나옵니다. 다 쓰면 프론트 `aws/delete-frontend.sh` → `aws/delete-cluster.sh`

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

### ③ AWS 공용 인프라

```mermaid
flowchart LR
    CC["create-cluster.sh"] --> EC["eksctl-cluster.yaml<br/>클러스터"]
    CC --> SC["10-storageclass.yaml<br/>EBS 디스크"]
    CC --> GC["20-gatewayclass.yaml<br/>ALB 컨트롤러"]
    CC --> GW["30-gateway.yaml<br/>ALB 입구"]
    HR["k8s/eks/httproute.yaml<br/>/api 라우트"] -. "parentRef" .-> GW
    CFY["프론트 레포<br/>aws/cloudfront.yaml"] -. "/api/* 를 ALB로" .-> GW

    classDef aws fill:#F1EFE8,stroke:#5F5E5A,color:#2C2C2A
    class CC,EC,SC,GC,GW,HR,CFY aws
```

<details>
<summary><b>📋 파일별 상세 표 펼치기</b></summary>

| 파일 | 책임 | 언제 |
|---|---|---|
| `Dockerfile` | Spring 코드를 `kkn-board-api` 이미지로 빌드 | Compose · K8s · EKS |
| `docker-compose.yml` | API + MySQL 컨테이너, 포트 8080/3307 | 로컬 |
| `.env` · `.env.example` | Compose · VS Code용 DB 비밀번호 / 예시 | 로컬 |
| `application.properties` | 기본 설정 (계정은 비워 두고 환경변수로 주입), CORS 허용 주소 | 항상 |
| `config/WebConfig.java` | `/api/**` CORS 허용: `localhost:3000`, `*.cloudfront.net` (`CORS_ALLOWED_ORIGINS`로 변경) | 항상 |
| `config/application.properties` | IDE에서 로컬 MySQL 접속 계정 | VS Code · IntelliJ |
| `k8s/kustomization.yaml` | namespace + DB + API + Secret 묶음 | 로컬 K8s |
| `k8s/10-kkn-board-db.yaml` | MySQL StatefulSet · headless Service · PVC | K8s · EKS |
| `k8s/20-kkn-board-api.yaml` | API Deployment ×2 · Service · DB 대기 initContainer | K8s · EKS |
| `k8s/db-secret.env` | Secret `kkn-board-db-secret` 원본 값 | K8s · EKS |
| `k8s/eks/kustomization.yaml` | 로컬 설정 + ECR 이미지 + 라우트 | EKS |
| `k8s/eks/httproute.yaml` | `/api/*` → API Service | EKS |
| `k8s/eks/targetgroupconfig.yaml` | ALB → Pod IP 직접 전달, 헬스체크 `/api/board` | EKS |
| `k8s/eks/deploy.sh` | 빌드 → ECR 푸시 → EKS 적용 | EKS |
| `aws/eksctl-cluster.yaml` | EKS Auto Mode 클러스터 `kkn-board` | EKS 생성 |
| `aws/platform/30-gateway.yaml` | 인터넷용 ALB + HTTP:80 (CloudFront의 `/api/*`가 여기로 옴) | EKS 생성 |
| `aws/create-cluster.sh` · `delete-cluster.sh` | 클러스터 + Gateway 생성 / 전부 삭제 | EKS |
| `kkn-board.code-workspace` · `.vscode/` | 두 레포 한 창 열기 · F5로 Spring + `npm start` 동시 실행 · 태스크 버튼 | 개발 |

</details>

> 🔒 표시 파일은 **Git에 올라가지 않습니다.** 레포에는 값이 빈 `*.example`만 있어요.

---

## 🚀 빠른 시작

```bash
# 1) 비밀값 파일 만들기 (처음 한 번 · 값 채우기)
cp .env.example .env
cp config/application.properties.example config/application.properties
cp k8s/db-secret.env.example k8s/db-secret.env

# 2) 백엔드 + DB 실행
docker compose up -d --build
curl http://localhost:8080/api/board

# 3) 프론트(kkn-board-web)에서 npm install && npm start → http://localhost:3000
```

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
- [ ] **4단계** 앱 정리: Actuator 헬스체크 · 게시판 타입/생성일 버그 수정
- [ ] **5단계** CI: GitHub Actions 빌드 · 테스트 → ECR 푸시 (커밋 해시 태그)
- [ ] **6단계** AWS 배포: EKS Auto Mode + Gateway API(API) · S3 + CloudFront(화면) *(파일 작성 완료)*
- [ ] **7단계** 운영 수준: RDS 분리 · Secrets Manager · 도메인 + HTTPS · ArgoCD

**설계 원칙**
- 🧩 프론트 · 백엔드 레포 분리, 각자 이미지와 배포 설정 보유
- 🔁 같은 코드가 모든 환경에서 동작 (상대경로 API · 환경변수 설정)
- 🔒 비밀번호는 Git에 넣지 않음
- 🏢 공용 인프라(Gateway · 클러스터)와 앱 라우트(HTTPRoute) 분리
- 🪶 화면은 정적 파일로만 배포 (서버 없음: S3 + CloudFront), 경로 나누기는 CloudFront · Gateway가 담당
