# 📚 kkn-board로 배우는 운영 인프라

이 문서는 kkn-board에 세팅한 개념을 **"그게 뭔지 → 왜 쓰는지 → 이 프로젝트 어디에 있는지"** 순서로 정리한 공부 자료입니다.
위에서부터 차례로 읽으면 요청 한 번이 사용자 → AWS → DB까지 어떻게 흘러가는지, 그리고 그걸 누가 어떻게 만들고 배포하는지 이해할 수 있게 구성했습니다.

> 표기: 📁 = 이 프로젝트에서 해당 개념이 들어 있는 파일

---

## 목차
1. [큰 그림: 요청 한 번의 여행](#1-큰-그림-요청-한-번의-여행)
2. [컨테이너와 Docker](#2-컨테이너와-docker)
3. [Kubernetes 기본](#3-kubernetes-기본)
4. [Kubernetes Gateway API](#4-kubernetes-gateway-api)
5. [화면 배포: S3 + CloudFront](#5-화면-배포-s3--cloudfront)
6. [네트워크: VPC · 서브넷 · AZ](#6-네트워크-vpc--서브넷--az)
7. [EKS Auto Mode](#7-eks-auto-mode)
8. [DB: RDS Multi-AZ와 Flyway](#8-db-rds-multi-az와-flyway)
9. [비밀 관리: 비밀번호와 AWS 키](#9-비밀-관리-비밀번호와-aws-키)
10. [Terraform: 인프라를 코드로](#10-terraform-인프라를-코드로)
11. [CI/CD와 GitOps](#11-cicd와-gitops)
12. [앱의 운영 준비](#12-앱의-운영-준비)
13. [보안과 모니터링](#13-보안과-모니터링)
14. [용어 사전](#14-용어-사전)
15. [스스로 점검하기](#15-스스로-점검하기)
16. [강의 노트 개념 지도 (도커·쿠버네티스 노트 ↔ kkn-board)](#16-강의-노트-개념-지도)
17. [멀티테넌트: 도메인별 DB 스키마](#17-멀티테넌트-도메인별-db-스키마)
18. [테넌트별 배포: 차트 1개, Pod·노드는 따로](#18-테넌트별-배포-차트-1개-pod노드는-따로)
19. [MyBatis: SQL을 직접 쓰는 방식](#19-mybatis-sql을-직접-쓰는-방식)

---

## 1. 큰 그림: 요청 한 번의 여행

사용자가 `https://board.example.com/read-board/1` 을 열고 글을 불러오는 과정입니다.

```mermaid
sequenceDiagram
    participant U as 🌐 브라우저
    participant CF as CloudFront + WAF
    participant S3 as S3
    participant ALB as 내부 ALB (Gateway)
    participant API as Spring Pod
    participant DB as RDS MySQL

    U->>CF: GET /read-board/1
    Note over CF: WAF 검사 → Function이 /index.html 로 바꿈
    CF->>S3: index.html, JS
    S3-->>U: React 화면
    U->>CF: GET /api/board/1
    CF->>ALB: VPC origin (AWS 내부망)
    ALB->>API: HTTPRoute /api → Pod
    API->>DB: SELECT
    DB-->>U: JSON 응답
```

핵심은 **"화면"과 "데이터"가 다른 길로 간다**는 점입니다.
- **화면:** 미리 만들어 둔 파일이라 S3에서 바로 내려줍니다.
- **데이터(`/api`):** 매번 계산해야 하므로 Spring까지 갑니다.

---

## 2. 컨테이너와 Docker

**개념.** 컨테이너는 "앱 + 앱이 돌아가는 데 필요한 모든 것(자바, 라이브러리, 설정)"을 하나로 포장한 상자입니다. 어느 컴퓨터에서 열어도 똑같이 동작합니다.
- **이미지:** 상자의 설계도(굽기 전 틀)
- **컨테이너:** 그 틀로 찍어낸 실행 중인 상자

**왜?** "내 컴퓨터에선 되는데 서버에선 안 돼요" 문제를 없앱니다.

**멀티 스테이지 빌드.** 1단계에서 Maven으로 빌드하고, 2단계에는 실행에 필요한 JRE와 jar만 담습니다. 그래서 이미지가 작고 안전합니다.
📁 `Dockerfile`

**Docker Compose.** 여러 컨테이너(Spring + MySQL)를 한 파일로 같이 띄웁니다. 로컬 개발용입니다.
📁 `docker-compose.yml`, `.env`(비밀번호, Git 제외)

**non-root 실행.** 컨테이너 안에서 관리자(root)가 아닌 일반 사용자로 실행합니다. 뚫려도 피해가 작아집니다.
📁 `Dockerfile`의 `USER 1000`, `deploy/chart/templates/deployment.yaml`의 `runAsNonRoot`

---

## 3. Kubernetes 기본

**개념.** 컨테이너를 여러 대의 서버에 나눠 띄우고, 죽으면 다시 살리고, 트래픽이 늘면 늘려 주는 **컨테이너 관리자**입니다.

| 리소스 | 비유 | 하는 일 | 📁 |
|---|---|---|---|
| **Pod** | 상자 하나 | 컨테이너가 실제로 도는 단위 | — |
| **Deployment** | 상자 공장 | "Pod를 항상 N개 유지해" + 무중단 교체 | `deploy/chart/templates/deployment.yaml` |
| **Service** | 대표 전화번호 | Pod가 바뀌어도 고정된 주소 `kkn-board-api:8080` | `deploy/chart/templates/deployment.yaml` |
| **Namespace** | 사무실 층 | 리소스 묶음 `kkn-board` | `infra/k8s-platform/10-gateway.yaml` |
| **ConfigMap / Secret** | 설정 쪽지 / 금고 | 환경변수로 주입 | `deploy/shared/external-secret.yaml` |
| **StatefulSet + PVC** | 이름표 붙은 상자 + 전용 서랍 | DB처럼 데이터가 남아야 하는 것 (로컬용) | `k8s/10-kkn-board-db.yaml` |
| **HPA** | 자동 인원 조절 | CPU 70% 넘으면 Pod 늘림 (2~6개) | `deploy/chart/templates/hpa.yaml` |
| **PDB** | 최소 근무 인원 | 업데이트 중에도 최소 1개 유지 | `deploy/chart/templates/pdb.yaml` |

**프로브 (건강검진)**

| 프로브 | 질문 | 실패하면 | 📁 경로 |
|---|---|---|---|
| startup | "다 켜졌어?" | 기다림 (켜지는 동안 다른 검사 안 함) | `/actuator/health/liveness` |
| readiness | "손님 받을 수 있어?" | 트래픽 안 보냄 | `/actuator/health/readiness` |
| liveness | "살아 있어?" | 컨테이너 재시작 | `/actuator/health/liveness` |

**무중단 배포 (RollingUpdate).** `maxUnavailable: 0`, `maxSurge: 1`로 설정하면 새 Pod 하나가 준비된 다음에 옛 Pod 하나를 내립니다. 그래서 배포 중에도 항상 2개 이상이 응답합니다.

**kustomize.** 같은 yaml을 환경별로 조금씩 바꿔 쓰는 도구입니다. 운영의 이미지 주소·태그는 `kustomization.yaml`의 `images:`에서 바꿉니다.
📁 `k8s/kustomization.yaml`(로컬), `deploy/values-prod.yaml`(운영)

---

## 4. Kubernetes Gateway API

**개념.** 클러스터 밖에서 들어온 요청을 경로나 도메인을 보고 알맞은 Service로 보내는 **교통정리 규칙**입니다. Ingress의 다음 세대 표준입니다.

| 리소스 | 비유 | 누가 관리 | 📁 |
|---|---|---|---|
| **GatewayClass** | "어느 회사 신호등을 쓸지" | 플랫폼 | `infra/k8s-platform/00-gatewayclass.yaml` |
| **Gateway** | 교차로 하나 = **ALB 1개** | 플랫폼 | `infra/k8s-platform/10-gateway.yaml` |
| **HTTPRoute** | "`/api`는 저쪽으로" 표지판 | 앱 팀 | `deploy/chart/templates/httproute.yaml` |

**왜 나눠?** 인프라 담당은 입구(ALB)만, 앱 개발자는 자기 경로 규칙만 관리하면 됩니다. 서로의 설정을 건드릴 일이 없습니다.

**EKS에서는** `eks.amazonaws.com/gateway-alb` 컨트롤러가 Gateway를 보고 실제 ALB를 만듭니다.
- **LoadBalancerConfiguration:** `scheme: internal`로 **인터넷에서 안 보이는 ALB**를 만듭니다.
- **TargetGroupConfiguration:** ALB가 Pod IP로 바로 보내고(`ip`), 헬스체크 경로를 지정합니다.

---

## 5. 화면 배포: S3 + CloudFront

**왜 nginx가 없나?** React를 `npm run build`하면 HTML·JS·CSS 파일만 남습니다. 파일을 내려주는 건 S3로 충분하므로 서버(Pod)를 계속 켜 둘 필요가 없습니다.

| 구성 | 하는 일 | 📁 |
|---|---|---|
| **S3** | 빌드 파일 저장. 비공개라 직접 접근 불가 | `infra/terraform/frontend.tf` |
| **CloudFront** | 전 세계 캐시(CDN), HTTPS, 경로별로 보낼 곳 나누기 | `frontend.tf` |
| **OAC** | "CloudFront만 S3를 읽을 수 있다"는 출입증 | `frontend.tf` |
| **CloudFront Function** | `/read-board/1` 같은 화면 경로를 `/index.html`로 바꿔 새로고침 404 방지 | `frontend.tf` |
| **VPC origin** | CloudFront가 **내부 ALB**에 AWS 내부망으로 접속 | `frontend.tf` |

**캐시 전략.** 파일 이름에 해시가 붙는 `static/`은 1년 동안 캐시하고, `index.html`은 매번 새로 확인합니다. 배포하면 바로 새 화면이 보이면서도 빠릅니다.
📁 kkn-board-web `aws/deploy.sh`

---

## 6. 네트워크: VPC · 서브넷 · AZ

**VPC.** AWS 안에 만든 **나만의 사설 네트워크**입니다.

**AZ (가용 영역).** 같은 리전(서울) 안에서 전기·건물이 분리된 데이터센터입니다. **2개 AZ에 나눠 두면 한 곳이 통째로 죽어도 서비스가 유지됩니다.**

**서브넷 3층 구조** 📁 `infra/terraform/vpc.tf`

| 서브넷 | 들어가는 것 | 인터넷 |
|---|---|---|
| public | NAT Gateway | 들어오고 나감 |
| private (app) | EKS 노드, 내부 ALB | 나가기만 (NAT 경유) |
| database | RDS | **완전 차단** |

- **NAT Gateway:** private에서 밖으로만 나갈 수 있게 하는 출구입니다(이미지 받기 등). AZ마다 하나씩 둬서 출구도 이중화합니다.
- **보안그룹:** 서버 단위 방화벽입니다. RDS는 **EKS에서 3306 포트로 오는 것만** 받습니다.
📁 `infra/terraform/rds.tf`

---

## 7. EKS Auto Mode

**EKS.** AWS가 Kubernetes의 두뇌(컨트롤 플레인)를 대신 운영해 주는 서비스입니다.

**Auto Mode.** 두뇌뿐 아니라 **일꾼(노드), 로드밸런서, 디스크까지** AWS가 관리합니다.
- Pod가 늘면 노드를 알아서 추가하고, 줄면 정리합니다.
- Gateway API 컨트롤러가 내장돼 있어서 따로 설치할 필요가 없습니다.

📁 `infra/terraform/eks.tf` (`compute_config.enabled = true`)
**metrics-server:** HPA가 CPU 사용률을 읽는 데 필요합니다.

---

## 8. DB: RDS Multi-AZ와 Flyway

**RDS.** AWS가 관리해 주는 MySQL입니다. 설치, 패치, 백업을 맡깁니다.

| 설정 | 의미 | 📁 `infra/terraform/rds.tf` |
|---|---|---|
| `multi_az = true` | 다른 AZ에 대기 DB가 있다가 장애 시 1~2분 안에 자동 전환 | |
| `backup_retention_period = 7` | 매일 자동 백업, 7일 안의 아무 시점으로 복구 가능 | |
| `storage_encrypted` | 디스크 암호화 | |
| `deletion_protection` | 실수로 지우는 것 방지 | |
| `publicly_accessible = false` | 인터넷에서 접속 불가 | |

**Flyway (스키마 버전 관리).** 테이블 구조를 SQL 파일로 버전을 매겨 관리합니다.
- `V1__create_board.sql` → 다음 변경은 `V2__add_created_at.sql` 처럼 추가합니다.
- 앱이 켜질 때 아직 적용 안 된 버전만 순서대로 실행합니다.
- 앱(MyBatis)은 SQL만 실행하고 테이블 구조는 바꾸지 않습니다. 구조 변경은 항상 Flyway 파일로만 → 운영 DB를 앱이 마음대로 바꾸는 사고를 막습니다.

📁 `src/main/resources/db/migration/`, `application.properties`

---

## 9. 비밀 관리: 비밀번호와 AWS 키

**원칙: 비밀은 Git에 넣지 않고, AWS 키는 아예 만들지 않는다.**

### DB 비밀번호가 Spring까지 가는 길

```mermaid
flowchart LR
    TF["Terraform<br/>ephemeral 비밀번호 생성"] -- "write-only" --> RDS[("RDS")]
    TF -- "write-only" --> SM{{"Secrets Manager<br/>kkn-board/prod/rds-master"}}
    SM -- "Pod Identity로 읽기" --> ESO["External Secrets"]
    ESO --> KS["K8s Secret<br/>kkn-board-api-secret"]
    KS -- "환경변수" --> API["Spring"]
```

- **ephemeral + write-only:** 비밀번호가 Terraform 실행 중에만 메모리에 있다가 RDS와 Secrets Manager에 전달됩니다. **state 파일에도 남지 않습니다.**
  📁 `infra/terraform/rds.tf`, `secrets.tf`
- **External Secrets Operator:** Secrets Manager의 값을 K8s Secret으로 자동 복사합니다(1시간마다 갱신). yaml에는 "어디서 가져올지"만 있고 값은 없습니다.
  📁 `deploy/shared/external-secret.yaml`, `infra/k8s-platform/20-cluster-secret-store.yaml`

### AWS 키 없이 인증하기

| 누가 | 방식 | 비유 |
|---|---|---|
| GitHub Actions | **OIDC**: GitHub이 "이건 kkn-board-api의 main 브랜치 작업이야"라는 신분증을 발급하면, AWS가 확인하고 **1시간짜리 임시 출입증**을 줌 | 매번 신분증 보여 주고 일회용 출입증 받기 |
| 클러스터 안 서비스 | **Pod Identity**: 특정 서비스어카운트에 IAM 역할을 연결 | 직원증에 권한이 들어 있음 |
| 내 맥 | `aws configure sso` | 내 계정으로 로그인 |

**최소 권한.** 백엔드 배포 역할은 ECR 푸시만, 프론트 배포 역할은 S3 업로드와 CloudFront 캐시 갱신만 할 수 있습니다.
📁 `infra/terraform/github-oidc.tf`, `addons.tf`

---

## 10. Terraform: 인프라를 코드로

**개념.** AWS 콘솔에서 클릭으로 만들던 것을 **코드로 적어 두고 명령 한 번에 똑같이 만드는** 도구(IaC)입니다.

| 용어 | 뜻 |
|---|---|
| provider | 어떤 클라우드를 다룰지 (`aws`, `helm`) |
| resource | 만들 것 하나 (`aws_db_instance`) |
| module | 남이 잘 만들어 둔 묶음 (`terraform-aws-modules/vpc`, `/eks`) |
| variable / output | 입력값 / 결과값 |
| **state** | "지금 실제로 뭐가 만들어져 있는지" 기록. 운영에서는 S3에 암호화해 보관 (`backend.tf`) |
| `plan` → `apply` | 변경 미리보기 → 실제 적용 |

**왜?** 누가 만들어도 같은 결과가 나오고, 변경 이력이 Git에 남고, 지우고 다시 만들기도 쉽습니다.
📁 `infra/terraform/*.tf`, `terraform.tfvars.example`

**2단계 적용 이유.** 내부 ALB는 Terraform이 아니라 **Gateway 컨트롤러가** 만듭니다. 그래서 1차 apply로 클러스터를 만들고, Gateway가 ALB를 만든 뒤 그 주소로 2차 apply를 해서 CloudFront에 연결합니다.
📁 `infra/scripts/bootstrap.sh`

---

## 11. CI/CD와 GitOps

| 단계 | 뜻 | 📁 |
|---|---|---|
| **CI** (지속적 통합) | PR마다 자동으로 빌드·테스트 | `.github/workflows/ci.yml` |
| **CD** (지속적 배포) | main에 머지되면 이미지 빌드 → ECR 푸시 | `.github/workflows/cd.yml` |
| **GitOps** | "Git에 적힌 상태 = 운영 상태". ArgoCD가 Git을 감시하다가 다르면 맞춤 | `infra/argocd/kkn-board-api-prod.yaml` |

```mermaid
flowchart LR
    M["main 머지"] --> B["이미지 빌드<br/>태그 = 커밋 해시"] --> E[("ECR")]
    B --> T["deploy/values-prod.yaml 태그 수정 커밋"] --> A["ArgoCD 감지"] --> K["EKS 배포"]
```

- **커밋 해시 태그 + IMMUTABLE:** 이미지 이름만 보고 어떤 코드인지 알 수 있고, 같은 태그로 덮어쓸 수 없습니다.
- **롤백:** 문제가 생기면 `deploy/values-prod.yaml`의 태그를 이전 값으로 되돌리는 커밋 하나면 ArgoCD가 되돌립니다.
- **selfHeal:** 누가 클러스터에서 손으로 바꿔도 Git 상태로 되돌립니다.

---

## 12. 앱의 운영 준비

| 항목 | 왜 | 📁 |
|---|---|---|
| **Spring Actuator** | `/actuator/health`로 상태 확인. DB 조회 없이 가볍게 | `pom.xml`, `application.properties` |
| **graceful shutdown** | 종료 신호가 오면 처리 중인 요청을 끝내고 내려감 (최대 20초) | `application.properties` |
| **preStop sleep 10** | 로드밸런서가 이 Pod를 목록에서 빼는 동안 기다림 → 배포 중 에러 0 | `deploy/chart/templates/deployment.yaml` |
| **CORS 설정 분리** | 허용 주소를 코드가 아닌 설정으로 (`localhost:3000`, `*.cloudfront.net`) | `config/WebConfig.java` |
| **JVM 메모리** | 컨테이너 메모리의 75%만 쓰게 (`MaxRAMPercentage`) | `deploy/chart/templates/deployment.yaml` |
| **AZ 분산** | Pod를 여러 AZ에 골고루 | `topologySpreadConstraints` |

---

## 13. 보안과 모니터링

**WAF.** CloudFront 앞에서 SQL 인젝션 같은 흔한 공격 패턴(AWS 관리형 규칙)을 막고, **IP당 5분에 2000건**이 넘으면 차단합니다.
📁 `infra/terraform/waf.tf`

**보안 겹겹이 (심층 방어)**
```
인터넷 → [WAF] → CloudFront(HTTPS) → [VPC origin] → 내부 ALB → [보안그룹] → Pod → [보안그룹] → RDS
```

**모니터링**

| 무엇 | 어떻게 | 📁 |
|---|---|---|
| Pod·노드 CPU/메모리, 로그 | CloudWatch Container Insights | `addons.tf` |
| RDS CPU 80%↑, 디스크 2GB↓, 연결 수 | CloudWatch 알람 → SNS → 이메일 | `monitoring.tf` |
| EKS API·감사 로그 | `enabled_log_types` | `eks.tf` |
| RDS 에러·슬로우 쿼리 | `enabled_cloudwatch_logs_exports` | `rds.tf` |

---

## 14. 용어 사전

| 용어 | 한 줄 설명 |
|---|---|
| AZ | 리전 안의 분리된 데이터센터 |
| ALB | HTTP 요청을 경로별로 나눠 주는 AWS 로드밸런서 |
| CDN | 전 세계에 캐시를 두고 가까운 곳에서 응답 |
| ECR | AWS의 Docker 이미지 저장소 |
| HPA | Pod 수 자동 조절 |
| IaC | 인프라를 코드로 관리 |
| IAM Role | "이 일을 할 수 있는 권한 묶음" (사람 대신 서비스가 씀) |
| NAT | private 서브넷의 외부 출구 |
| OAC | CloudFront 전용 S3 출입증 |
| OIDC | 신분증을 확인하고 임시 권한을 주는 표준 방식 |
| PDB | 최소 유지 Pod 수 |
| Pod Identity | K8s 서비스어카운트에 AWS 권한 연결 |
| Multi-AZ | 다른 AZ에 대기 복제본 |
| GitOps | Git = 운영 상태, 자동 동기화 |

---

## 15. 스스로 점검하기

아래 질문에 답할 수 있으면 이 구조를 이해한 겁니다. (답은 위 장에 있어요)

1. 화면 요청과 `/api` 요청은 각각 어떤 경로로 갈까요? 왜 다르게 보낼까요? → 1장, 5장
2. Gateway와 HTTPRoute를 왜 다른 사람이 관리하나요? → 4장
3. ALB를 internal로 만들면 CloudFront는 어떻게 접속하나요? → 5장 VPC origin
4. AZ 하나가 통째로 죽으면 어떤 일이 일어나나요? (앱 · DB · NAT 각각) → 6장, 8장
5. 운영 DB 비밀번호는 어디에서 생겨서 어디에 저장되고, Spring은 어떻게 받나요? → 9장
6. GitHub Actions는 AWS 키 없이 어떻게 ECR에 푸시하나요? → 9장 OIDC
7. 잘못된 버전이 배포됐어요. 가장 빠르게 되돌리는 방법은? → 11장
8. readiness와 liveness의 차이는? 둘 다 실패하면 각각 무슨 일이 생기나요? → 3장
9. 테이블 구조를 앱이 아니라 Flyway 파일로 관리하는 이유는? → 8장
10. Terraform을 왜 두 번 apply 하나요? → 10장

---

## 16. 강의 노트 개념 지도

「개발자를 위한 쉬운 도커」·「그림으로 배우는 쿠버네티스」 강의 노트(`docker_k8s_study_notes.md`)의 개념을 **kkn-board 어디에 썼는지 / 왜 안 썼는지**로 짝지은 표입니다.
✅ = 적용, ➖ = 이 프로젝트엔 불필요 (이유 적음), 🔧 = 운영 중 명령으로 쓰는 것

### 16-1. 애플리케이션 외부 노출 (노트 9장)

| 개념 | 한 줄 | kkn-board |
|---|---|---|
| port-forward | 내 PC ↔ 파드 임시 연결 | ✅ 로컬 K8s에서 `kubectl port-forward svc/kkn-board-api 8080:8080`, ArgoCD 화면 열기 |
| HostPort / hostNetwork | 노드 포트를 파드에 직접 연결 | ➖ 파드 위치를 알아야 하고 포트 충돌 → 실서비스 부적합 |
| NodePort | 모든 노드에 30000번대 포트 | ➖ 예전 프론트 로컬 K8s(30080)에서 썼다가 nginx 제거로 삭제 |
| LoadBalancer | 서비스마다 외부 IP | ➖ 서비스마다 로드밸런서 비용 → Gateway 하나로 대체 |
| ExternalName | 서비스 이름 → 외부 도메인 | ➖ RDS 주소는 Secrets Manager의 URL로 전달 (대안: `kkn-board-db` ExternalName → RDS 엔드포인트로 로컬과 이름 통일 가능) |
| ClusterIP | 기본 타입, 내부 통신 | ✅ `kkn-board-api` Service — `deploy/chart/templates/deployment.yaml` |
| Headless (`clusterIP: None`) | 파드별 IP·도메인 | ✅ 로컬 MySQL StatefulSet용 — `k8s/10-kkn-board-db.yaml` |
| Endpoints | 서비스의 실제 목적지 목록 | ✅ 자동 생성 (readiness 실패 Pod는 여기서 빠짐) |
| Ingress | 경로별로 나누는 규칙 | ➖ Ingress NGINX 은퇴(2026.3) → Gateway API 사용 |
| **Gateway API** | GatewayClass → Gateway → HTTPRoute | ✅ `infra/k8s-platform/00·10`, `deploy/chart/templates/httproute.yaml` (내부 ALB) |
| 라벨 vs 애너테이션 | 고르는 이름표 vs 도구용 메모 | ✅ `app: kkn-board-api` 라벨로 Service·HPA·PDB·어피니티가 Pod를 찾음 |

### 16-2. 볼륨 (노트 10장)

| 개념 | 한 줄 | kkn-board |
|---|---|---|
| **emptyDir** | 파드 수명 동안의 임시 공간 | ✅ `/tmp` — 루트 파일시스템을 읽기 전용으로 잠그고 Tomcat 임시 파일만 여기에 (`deploy/chart/templates/deployment.yaml`, `k8s/20-…`) |
| hostPath | 노드 디렉터리 연결 | ➖ 노드에 묶이고 보안 위험, EKS Auto Mode 노드는 AWS가 관리 |
| NFS | 여러 파드가 공유 | ➖ 공유 파일이 없음 (필요하면 EKS에선 EFS) |
| PV / PVC | 저장소(관리자) ↔ 요청(개발자) 분리 | ✅ 로컬 MySQL — PVC 1Gi |
| StorageClass | PVC만 내면 PV 자동 생성 | ✅ 로컬은 Docker Desktop 기본 StorageClass. 운영은 DB가 RDS라 PV 불필요 |
| volumeClaimTemplates | StatefulSet 파드별 PVC | ✅ `k8s/10-kkn-board-db.yaml` |
| accessModes / reclaimPolicy | RWO·RWX / Retain·Delete | ✅ RWO 사용. 운영 데이터는 RDS 자동 백업 7일 + 삭제 시 최종 스냅샷 |

### 16-3. 노드 관리 (노트 11장)

| 개념 | 한 줄 | kkn-board |
|---|---|---|
| cordon / drain | 노드를 비우고 점검 | 🔧 Auto Mode는 노드 교체를 AWS가 하면서 drain 수행 → **PDB(`minAvailable: 1`)가 지켜 줌**. 수동 점검 시 `kubectl drain <노드> --ignore-daemonsets` |
| nodeName | 노드 이름으로 바로 배치 | ➖ 노드가 수시로 바뀌는 Auto Mode에선 금물 |
| label + nodeSelector | 레이블이 같은 노드만 | ➖ 정확히 일치만 가능 → 아래 어피니티로 대체 |
| **노드 어피니티** (required / preferred) | 필수·선호 조건으로 노드 고르기 | ✅ **선호(preferred) arm64** — 더 싼 Graviton 우선, 없으면 amd64 (`deploy/chart/templates/deployment.yaml`) |
| taints / tolerations | 노드가 파드를 거부 | ➖ 직접 걸진 않음. Auto Mode `system` 노드풀에 걸린 테인트 덕분에 우리 앱은 `general-purpose` 노드로 감 |

### 16-4. 파드 관리 (노트 12장)

| 개념 | 한 줄 | kkn-board |
|---|---|---|
| 파드 레이블 | 파드를 고르는 기준 | ✅ `app: kkn-board-api` |
| 정적 파드 | kubelet이 직접 띄움 | ➖ 컨트롤 플레인은 EKS가 관리 |
| restartPolicy | 끝났을 때 다시 시작할지 | ✅ Deployment 기본값 `Always` (CrashLoopBackOff는 알람·로그로 확인) |
| **Probe** (startup · liveness · readiness) | 재시작할지 / 트래픽 보낼지 | ✅ Actuator `/actuator/health/liveness·readiness` + ALB 헬스체크도 readiness |
| **Init 컨테이너** | 본 컨테이너 전 사전 작업 | ✅ 로컬 K8s `wait-for-db` (MySQL 준비 대기). 운영은 RDS가 항상 떠 있어 startupProbe로 충분 |
| 사이드카 / 앰배서더 / 어댑터 | 보조 컨테이너 패턴 | ➖ 로그·지표 수집은 CloudWatch 에이전트(DaemonSet)가 노드 단위로 처리 |
| **파드 안티 어피니티** | 같은 앱 Pod를 다른 노드로 | ✅ 선호(preferred), `topologyKey: kubernetes.io/hostname` (`deploy/chart/templates/deployment.yaml`) |
| 파드 어피니티 | 특정 Pod 옆에 두기 | ➖ 함께 붙어야 할 캐시 등 없음 |
| **토폴로지 분배** | 구역마다 Pod 고르게 | ✅ `topology.kubernetes.io/zone`, `maxSkew: 1` (AZ 장애 대비) |

### 16-5. AKS vs EKS (노트 13장)

| 노트 항목 | kkn-board 선택 |
|---|---|
| 노드까지 맡기는 모드 | ✅ **EKS Auto Mode** (`infra/terraform/eks.tf`) |
| 파드가 클라우드 권한 쓰기 | ✅ **EKS Pod Identity** (External Secrets · CloudWatch) — IRSA 아님 |
| 로드밸런서 / 인그레스 | ✅ Auto Mode 내장 ALB 컨트롤러 + **Gateway API** |
| 블록 스토리지 | ➖ 운영 DB가 RDS라 EBS PV 없음 |
| 이미지 저장소 | ✅ ECR (불변 태그 · 스캔) |
| 모니터링 | ✅ CloudWatch Container Insights |
| 비밀 값 보관 | ✅ Secrets Manager (External Secrets로 동기화) |
| 사용자 인증 | ✅ IAM + Access Entry (`enable_cluster_creator_admin_permissions`) |
| VPC CNI 서브넷 IP 소진 주의 | ✅ private 서브넷을 `/23`(약 500개 IP) × 2로 넉넉히 (`vpc.tf`) |
| 컨트롤 플레인 요금 $0.10/시간 | ⚠️ 켜 두면 월 약 $73 + 노드·NAT·RDS → 안 쓸 때 `terraform destroy` |

### 16-6. 도커 노트 (1~8장)

| 개념 | kkn-board |
|---|---|
| 이미지 · 컨테이너 · 레이어 | ✅ `Dockerfile` 멀티 스테이지 (Maven 빌드 → JRE 실행) |
| 캐싱 빌드 (잘 안 바뀌는 파일 먼저) | ✅ `pom.xml` 먼저 복사 → `dependency:go-offline` → 소스 복사 |
| `.dockerignore` | ✅ `target`, `.git`, 비밀 파일 제외 |
| 도커 네트워크 · DNS | ✅ compose 기본 네트워크에서 `kkn-board-db` 이름으로 접속 |
| 포트포워딩 `-p` | ✅ 8080(API), 3307(DB — 로컬 MySQL 3306과 충돌 피함) |
| 볼륨 (DB 데이터 보존) | ✅ `mysql-data` 볼륨 (`down -v` 하면 삭제) |
| 환경 변수로 설정 분리 | ✅ `SPRING_DATASOURCE_*`, `CORS_ALLOWED_ORIGINS` |
| 리소스 제한 · JVM 힙 | ✅ K8s `resources` + `-XX:MaxRAMPercentage=75` |
| Nginx 프록시 (3 Tier) | ➖ 2026-12-02 제거 → CloudFront + Gateway가 대신 |
| DB 이중화 (Primary-Standby) | ✅ RDS **Multi-AZ** (대기 DB 자동 전환) |
| GitHub Actions · Secret | ✅ `.github/workflows` — 다만 **Docker Hub 비밀번호 Secret 대신 OIDC**로 키 자체를 없앰 |

---

## 17. 멀티테넌트: 도메인별 DB 스키마

**테넌트(tenant)** = 같은 서비스를 따로 쓰는 고객·팀 단위. 아파트 한 동(앱)에 여러 세대(테넌트)가 살지만 각자 자기 집(데이터)만 쓰는 구조입니다.

### 데이터를 나누는 3가지 방식

| 방식 | 구조 | 장점 | 단점 |
|---|---|---|---|
| DB 분리 | 테넌트마다 DB 서버 | 완전 격리 | 비용·관리 많음 |
| **스키마 분리** ✅ | DB 하나, 테넌트마다 스키마 | 격리 좋음 + 비용 적음 | 테넌트 수가 아주 많으면 관리 부담 |
| 행(row) 분리 | 테이블 하나, `tenant_id` 컬럼 | 가장 저렴 | 쿼리마다 조건 필수, 실수하면 섞임 |

kkn-board는 **스키마 분리**를 씁니다. MySQL에서 스키마 = 데이터베이스입니다.

### 요청 하나가 스키마를 찾아가는 길

```
a.board.com 접속
 → CloudFront (Host: a.board.com 그대로 전달 — Managed-AllViewer 정책)
 → 내부 ALB → Spring
 → TenantFilter: Host "a.board.com" → TENANT_MAPPING 에서 "board_a"
 → TenantContext(ThreadLocal)에 board_a 저장
 → MyBatis가 SQL을 실행하려고 커넥션을 꺼냄
 → TenantAwareDataSource 가 TenantContext(board_a)를 보고 커넥션을 board_a 로 전환 (setCatalog)
 → SELECT * FROM board  (= board_a.board)
 → 요청 끝나면 TenantContext 비움, 커넥션은 풀로 (HikariCP가 원래 스키마로 되돌림)
```

### 알아 둘 개념

| 개념 | 설명 | 📁 |
|---|---|---|
| ThreadLocal | 요청(스레드)마다 따로 보관되는 변수 — 동시에 온 a, b 요청이 섞이지 않음 | `TenantContext.java` |
| Servlet Filter | 컨트롤러보다 먼저 모든 요청을 거치는 관문 | `TenantFilter.java` |
| DataSource 감싸기 | 커넥션 풀을 `TenantAwareDataSource`로 감싸서 MyBatis·Flyway가 모르게 스키마 전환 | `TenancyConfig.java` |
| 커넥션 풀 공유 | 테넌트마다 풀을 만들지 않고 하나를 공유, 꺼낼 때 스키마만 전환 → DB 연결 수 절약 | `TenantAwareDataSource.java` |
| 스키마별 마이그레이션 | 같은 SQL을 모든 스키마에 → 테이블 구조 항상 동일, 새 테넌트는 자동 생성 | `TenantFlywayMigrator.java` |
| Host 헤더 신뢰 | 운영은 CloudFront가 넘긴 Host만, 로컬 개발 서버 프록시일 때만 `X-Forwarded-Host` | `TENANT_TRUST_FORWARDED_HOST` |
| 입력 검증 | 스키마 이름은 영문·숫자·`_`만 → SQL 주입 방지 | `TenantRegistry.java` |
| fallback / 404 | 모르는 도메인을 기본 스키마로 보낼지, 거절할지 | `TENANT_FALLBACK_TO_DEFAULT` |

### 스스로 점검
1. a.board.com과 b.board.com 요청이 동시에 와도 데이터가 섞이지 않는 이유는? (ThreadLocal + 요청 끝에 clear)
2. 운영에서 `X-Forwarded-Host`를 믿으면 안 되는 이유는? (사용자가 헤더를 조작해 다른 테넌트 데이터를 볼 수 있음)
3. 테넌트를 하나 추가하려면 어디를 바꾸나요? (ConfigMap 매핑 + Terraform 도메인 → 스키마는 자동 생성)
4. 스키마 분리가 행(row) 분리보다 안전한 이유는?


---

## 18. 테넌트별 배포: 차트 1개, Pod·노드는 따로

> 📁 `deploy/chart/`, `deploy/tenants/*.yaml`, `infra/argocd/kkn-board-tenants.yaml`

17장의 멀티테넌트는 "앱 하나가 Host를 보고 스키마를 고른다"였습니다. 운영에서는 여기서 한 걸음 더 나가서 **테넌트마다 Pod 묶음과 노드를 따로** 둡니다.

| 개념 | 비유 | 이 프로젝트 |
|---|---|---|
| **Helm 차트** | 붕어빵 틀 | `deploy/chart` — Deployment·Service·HPA·PDB·HTTPRoute·NodePool 틀 하나 |
| **values 파일** | 팥·슈크림 | `deploy/tenants/a.yaml` — 테넌트 이름·도메인·스키마·Pod 수 |
| **ApplicationSet** | 붕어빵 기계 | 값 파일마다 Application을 자동으로 찍어냄 (파일 추가 = 테넌트 추가) |
| **NodePool** (Auto Mode·Karpenter) | 전용 작업장 | `nodePool.enabled: true` 면 그 테넌트 전용 노드 |
| **테인트 + 톨러레이션** | "a팀 외 출입금지" 표지 + a팀 출입증 | 노드에 `kkn-board/tenant=a:NoSchedule`, a Pod만 톨러레이션 보유 |
| **nodeSelector** | "a 작업장으로 가라" | a Pod는 a 노드에만 |

**트래픽이 늘면 무슨 일이?**
1. a 도메인 요청 증가 → `kkn-board-api-a` Pod CPU 상승
2. a의 **HPA**가 Pod를 2 → 5개로 늘림
3. 새 Pod가 올라갈 자리가 없음(Pending) → Auto Mode가 **a NodePool에만** 노드 추가
4. 트래픽이 줄면 Pod 감소 → 빈 노드는 2분 뒤 정리(consolidation)
5. 그동안 main 테넌트 Pod·노드는 전혀 영향 없음 (**noisy neighbor 차단**)

**왜 "디플로이는 하나"인가?** 코드·이미지·차트·파이프라인은 하나라서, 머지 한 번이면 모든 테넌트가 같은 버전이 됩니다. 테넌트마다 다른 건 값 파일뿐입니다.

**비용 주의:** 전용 노드는 최소 1대씩 생기므로 테넌트가 많으면 비쌉니다. 작은 테넌트는 `nodePool.enabled: false` 로 공용 노드를 쓰고, 큰 테넌트만 전용으로 두세요. `cpuLimit` 이 그 테넌트의 노드 비용 상한입니다.

🔎 **점검 질문**
- 테넌트 b를 추가하려면 어떤 파일 2개를 바꾸나? (`deploy/tenants/b.yaml`, `terraform.tfvars` 의 `domain_names`)
- a Pod가 main 노드에 올라가지 않는 이유는? (nodeSelector)
- main Pod가 a 노드에 올라가지 않는 이유는? (테인트 — 톨러레이션이 없음)

---

## 19. MyBatis: SQL을 직접 쓰는 방식

> 📁 `mapper/BoardMapper.java`, `src/main/resources/mapper/BoardMapper.xml`, `entity/Board.java`, `application.properties`(mybatis.*)

| | JPA (예전) | MyBatis (지금) |
|---|---|---|
| SQL | 자동 생성 (`findAll()`) | **XML에 직접 작성** |
| 테이블 ↔ 객체 | `@Entity` · `@Column` | `resultType="Board"` + 언더스코어→카멜 자동 변환 |
| 조회 메서드 | `JpaRepository` 상속 | `@Mapper` 인터페이스 메서드 = XML의 `id` |
| 새 번호 받기 | `save()` 후 자동 | `useGeneratedKeys="true" keyProperty="no"` |

**흐름:** `BoardController` → `BoardService` → `BoardMapper.findAll()` → `BoardMapper.xml`의 `<select id="findAll">` 실행 → `Board` 목록

**새 쿼리 추가 연습 (제목 검색)**
1. `BoardMapper.java`에 `List<Board> searchByTitle(String keyword);`
2. `BoardMapper.xml`에
   ```xml
   <select id="searchByTitle" resultType="Board">
       SELECT no, type, title, contents, member_no FROM board
       WHERE title LIKE CONCAT('%', #{keyword}, '%')
   </select>
   ```
3. Service·Controller에 메서드 추가 (`GET /api/board/search?keyword=`)

⚠️ 값은 항상 `#{}` (안전한 바인딩). `${}`는 문자열을 그대로 붙여서 SQL 인젝션 위험이 있어요.
💡 실행되는 SQL 보기: `SQL_LOG_LEVEL=debug` 로 실행.
