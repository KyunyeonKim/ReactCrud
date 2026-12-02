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
📁 `Dockerfile`의 `USER 1000`, `k8s/prod/api.yaml`의 `runAsNonRoot`

---

## 3. Kubernetes 기본

**개념.** 컨테이너를 여러 대의 서버에 나눠 띄우고, 죽으면 다시 살리고, 트래픽이 늘면 늘려 주는 **컨테이너 관리자**입니다.

| 리소스 | 비유 | 하는 일 | 📁 |
|---|---|---|---|
| **Pod** | 상자 하나 | 컨테이너가 실제로 도는 단위 | — |
| **Deployment** | 상자 공장 | "Pod를 항상 N개 유지해" + 무중단 교체 | `k8s/prod/api.yaml` |
| **Service** | 대표 전화번호 | Pod가 바뀌어도 고정된 주소 `kkn-board-api:8080` | `k8s/prod/api.yaml` |
| **Namespace** | 사무실 층 | 리소스 묶음 `kkn-board` | `k8s/prod/namespace.yaml` |
| **ConfigMap / Secret** | 설정 쪽지 / 금고 | 환경변수로 주입 | `k8s/prod/external-secret.yaml` |
| **StatefulSet + PVC** | 이름표 붙은 상자 + 전용 서랍 | DB처럼 데이터가 남아야 하는 것 (로컬용) | `k8s/10-kkn-board-db.yaml` |
| **HPA** | 자동 인원 조절 | CPU 70% 넘으면 Pod 늘림 (2~6개) | `k8s/prod/hpa.yaml` |
| **PDB** | 최소 근무 인원 | 업데이트 중에도 최소 1개 유지 | `k8s/prod/pdb.yaml` |

**프로브 (건강검진)**

| 프로브 | 질문 | 실패하면 | 📁 경로 |
|---|---|---|---|
| startup | "다 켜졌어?" | 기다림 (켜지는 동안 다른 검사 안 함) | `/actuator/health/liveness` |
| readiness | "손님 받을 수 있어?" | 트래픽 안 보냄 | `/actuator/health/readiness` |
| liveness | "살아 있어?" | 컨테이너 재시작 | `/actuator/health/liveness` |

**무중단 배포 (RollingUpdate).** `maxUnavailable: 0`, `maxSurge: 1`로 설정하면 새 Pod 하나가 준비된 다음에 옛 Pod 하나를 내립니다. 그래서 배포 중에도 항상 2개 이상이 응답합니다.

**kustomize.** 같은 yaml을 환경별로 조금씩 바꿔 쓰는 도구입니다. 운영의 이미지 주소·태그는 `kustomization.yaml`의 `images:`에서 바꿉니다.
📁 `k8s/kustomization.yaml`(로컬), `k8s/prod/kustomization.yaml`(운영)

---

## 4. Kubernetes Gateway API

**개념.** 클러스터 밖에서 들어온 요청을 경로나 도메인을 보고 알맞은 Service로 보내는 **교통정리 규칙**입니다. Ingress의 다음 세대 표준입니다.

| 리소스 | 비유 | 누가 관리 | 📁 |
|---|---|---|---|
| **GatewayClass** | "어느 회사 신호등을 쓸지" | 플랫폼 | `infra/k8s-platform/00-gatewayclass.yaml` |
| **Gateway** | 교차로 하나 = **ALB 1개** | 플랫폼 | `infra/k8s-platform/10-gateway.yaml` |
| **HTTPRoute** | "`/api`는 저쪽으로" 표지판 | 앱 팀 | `k8s/prod/httproute.yaml` |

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
- Hibernate는 `ddl-auto=validate`로 **검사만** 하고 테이블을 바꾸지 않습니다. 운영 DB를 앱이 마음대로 바꾸는 사고를 막습니다.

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
  📁 `k8s/prod/external-secret.yaml`, `infra/k8s-platform/20-cluster-secret-store.yaml`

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
    B --> T["k8s/prod 태그 수정 커밋"] --> A["ArgoCD 감지"] --> K["EKS 배포"]
```

- **커밋 해시 태그 + IMMUTABLE:** 이미지 이름만 보고 어떤 코드인지 알 수 있고, 같은 태그로 덮어쓸 수 없습니다.
- **롤백:** 문제가 생기면 `k8s/prod/kustomization.yaml`의 태그를 이전 값으로 되돌리는 커밋 하나면 ArgoCD가 되돌립니다.
- **selfHeal:** 누가 클러스터에서 손으로 바꿔도 Git 상태로 되돌립니다.

---

## 12. 앱의 운영 준비

| 항목 | 왜 | 📁 |
|---|---|---|
| **Spring Actuator** | `/actuator/health`로 상태 확인. DB 조회 없이 가볍게 | `pom.xml`, `application.properties` |
| **graceful shutdown** | 종료 신호가 오면 처리 중인 요청을 끝내고 내려감 (최대 20초) | `application.properties` |
| **preStop sleep 10** | 로드밸런서가 이 Pod를 목록에서 빼는 동안 기다림 → 배포 중 에러 0 | `k8s/prod/api.yaml` |
| **CORS 설정 분리** | 허용 주소를 코드가 아닌 설정으로 (`localhost:3000`, `*.cloudfront.net`) | `config/WebConfig.java` |
| **JVM 메모리** | 컨테이너 메모리의 75%만 쓰게 (`MaxRAMPercentage`) | `k8s/prod/api.yaml` |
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
9. `ddl-auto=update` 대신 Flyway를 쓰는 이유는? → 8장
10. Terraform을 왜 두 번 apply 하나요? → 10장
