# 🚀 kkn-board 배포 실습 가이드

내 맥에서 돌아가는 kkn-board를 **AWS 운영 환경에 처음부터 배포**하는 과정을 단계별로 따라 하는 문서입니다.
각 단계는 **🎯 목표 → 🤔 왜 → ⌨️ 명령 → ✅ 확인 → 🧯 막히면** 순서로 되어 있습니다.
개념이 낯설면 [STUDY.md](STUDY.md)의 해당 장을 같이 보세요.

> ⚠️ **6단계(`terraform apply`)부터 요금이 나옵니다.** 공부용이면 하루 안에 확인하고 13단계로 지우는 걸 권장합니다.
> ⚠️ Terraform 코드는 아직 실제 AWS에서 `plan`·`apply` 해 본 적이 없습니다. 첫 `plan`에서 오류가 나면 메시지를 그대로 공유해 주세요.

---

## 0장. 환경별 사용법 — DB · Docker · 쿠버네티스

같은 앱을 **4가지 방식**으로 띄울 수 있습니다. 바뀌는 건 "DB가 어디 있고, 비밀번호를 어디서 읽느냐"뿐입니다.

| | ① VS Code 직접 실행 | ② Docker Compose | ③ 로컬 쿠버네티스 | ④ AWS 운영 |
|---|---|---|---|---|
| 언제 | 코드 고치며 디버깅 | 평소 개발 (추천) | K8s 연습 | 실제 서비스 |
| API 실행 | F5 (Spring) | 컨테이너 | Pod | Pod (테넌트별) |
| DB | 맥에 설치한 MySQL `:3306` | MySQL 컨테이너 `:3307` | MySQL StatefulSet | **RDS** (Multi-AZ) |
| 비밀번호 위치 🔒 | `config/application.properties` | `.env` | `k8s/db-secret.env` | **Secrets Manager** |
| 예시 파일 | `config/application.properties.example` | `.env.example` | `k8s/db-secret.env.example` | (Terraform이 자동 생성) |
| 테넌트 매핑 | `localhost=default,...` | `docker-compose.yml` | `k8s/20-kkn-board-api.yaml` | `deploy/tenants/*.yaml` |

> 🔒 비밀번호 파일은 전부 Git 제외. **처음 한 번** `.example` 을 복사해서 값을 채우면 됩니다.

### ① VS Code 직접 실행 (DB만 맥에)
```bash
cp config/application.properties.example config/application.properties   # 내 MySQL 계정 입력
mysql -u root -p -e "CREATE DATABASE IF NOT EXISTS boarddb"
# VS Code: kkn-board.code-workspace 열기 → F5 → "Spring + React"
```
- 테이블은 Flyway가 자동 생성 (`db/migration/V1__create_board.sql`)
- 테넌트 스키마(`board_a`)까지 쓰려면 계정에 `CREATE` 권한 필요

### ② Docker Compose (추천)
```bash
cp .env.example .env              # MYSQL_ROOT_PASSWORD, MYSQL_PASSWORD 채우기
docker compose up -d --build      # DB + API
docker compose logs -f kkn-board-api
docker compose down               # 끄기 (데이터 유지)
docker compose down -v            # 끄기 + DB 데이터 삭제 (비밀번호 바꿨을 때 필수)
```
| 하고 싶은 것 | 명령 |
|---|---|
| DB 접속 | `docker compose exec kkn-board-db mysql -u board -p boarddb` 또는 DBeaver로 `localhost:3307` |
| API만 다시 빌드 | `docker compose up -d --build kkn-board-api` |
| 테넌트 확인 | `curl -H "Host: a.localhost" localhost:8080/api/board` |
- 처음 DB가 만들어질 때 `k8s/initdb/01-grant-tenant-schemas.sh` 가 실행돼 `board_*` 스키마 권한을 줌

### ③ 로컬 쿠버네티스 (Docker Desktop → Settings → Kubernetes 켜기)
```bash
cp k8s/db-secret.env.example k8s/db-secret.env    # 비밀번호 채우기
docker build -t kkn-board-api:1.0 .
kubectl apply -k k8s/                             # namespace + DB + API + Secret
kubectl -n kkn-board get pods -w
kubectl -n kkn-board port-forward svc/kkn-board-api 8080:8080
kubectl delete -k k8s/                            # 정리 (PVC는 남음)
```

### ④ AWS 운영 — 이 문서의 1~13단계

**DB:** RDS MySQL 1대(Multi-AZ)에 **테넌트마다 스키마** (`boarddb`, `board_a`, …). 비밀번호는 Terraform이 만들어 Secrets Manager에만 저장하고, External Secrets가 쿠버네티스 Secret으로 옮겨 줌 → 사람도 Git도 비밀번호를 모름.

**배포 구조: 차트 1개 + 테넌트별 Pod·노드**
```mermaid
flowchart TB
    subgraph GIT["Git (kkn-board-api)"]
        CH["deploy/chart<br/>틀 1개"]
        VP["deploy/values-prod.yaml<br/>이미지 태그 (공통)"]
        TM["tenants/main.yaml"]
        TA["tenants/a.yaml"]
    end
    AS["ArgoCD ApplicationSet"] --> AM["App: kkn-board-api-main"]
    AS --> AA["App: kkn-board-api-a"]
    GIT --> AS
    AM --> PM["Pod 2~6 · 공용 노드"]
    AA --> PA["Pod 2~10 · a 전용 NodePool"]
    PM --> R1[("RDS boarddb")]
    PA --> R2[("RDS board_a")]
```
| 테넌트 값 파일 항목 | 의미 |
|---|---|
| `tenant` | 이름 → 리소스 이름 `kkn-board-api-<tenant>` |
| `schema` / `host` | 이 테넌트의 DB 스키마 / 도메인 |
| `replicas.min·max` | HPA Pod 수 범위 |
| `nodePool.enabled` | `true` = 전용 노드(트래픽 늘면 이 테넌트 노드만 증가), `false` = 공용 노드 |
| `nodePool.cpuLimit` | 전용 노드 vCPU 합계 상한 = 비용 상한 |

---

## 전체 지도

```mermaid
flowchart TB
    S1["1 로컬에서 먼저 확인"] --> S2["2 AWS 계정 안전하게 준비"]
    S2 --> S3["3 도구 설치"]
    S3 --> S4["4 Terraform state 보관함"]
    S4 --> S5["5 설정값 작성 tfvars"]
    S5 --> S6["6 terraform plan · apply<br/>💰 요금 시작"]
    S6 --> S7["7 bootstrap.sh<br/>클러스터 초기 설정"]
    S7 --> S8["8 GitHub Variables 등록"]
    S8 --> S9["9 첫 배포 (PR 머지)"]
    S9 --> S10["10 동작 확인"]
    S10 --> S11["11 도메인 · 테넌트 (선택)"]
    S11 --> S12["12 운영하기"]
    S12 --> S13["13 정리 · 삭제"]
```

| 단계 | 하는 일 | 걸리는 시간 | 비용 |
|---|---|---|---|
| 1~5 | 준비 | 1시간 | 0원 |
| 6~7 | 인프라 생성 | 40분 (대부분 기다림) | 시작 |
| 8~10 | 배포·확인 | 30분 | 진행 중 |
| 13 | 삭제 | 30분 | 멈춤 |

### ⚡ EKS에 띄우기 — 명령만 모아 보기 (자세한 설명은 각 단계)
```bash
# [준비] 1회
brew install terraform awscli kubectl
aws configure sso && export AWS_PROFILE=kkn
cd ~/kkn-board-api/infra/terraform
cp terraform.tfvars.example terraform.tfvars      # admin_cidrs, alarm_email 등

# [6] AWS 리소스 생성 (EKS·RDS·ECR·CloudFront·ArgoCD) 💰
terraform init && terraform plan && terraform apply

# [7] 클러스터 초기 설정 + CloudFront /api 연결
cd ~/kkn-board-api && ./infra/scripts/bootstrap.sh

# [8] 출력값을 GitHub 레포 Variables 에 등록
terraform -chdir=infra/terraform output github_variables

# [9] PR 머지 → cd.yml 이 ECR 푸시 + 태그 커밋 → ArgoCD 가 EKS 에 배포
kubectl -n argocd get applications
kubectl -n kkn-board get pods -L kkn-board/tenant -w

# [10] 확인
curl "$(terraform -chdir=infra/terraform output -raw site_url)/api/board"

# [13] 다 봤으면 삭제
./infra/scripts/teardown.sh
```

---

## 1단계. 로컬에서 먼저 확인

🎯 **목표:** AWS에 올리기 전에 내 맥에서 앱이 제대로 도는지 확인합니다.

🤔 **왜?** AWS에서 문제가 생기면 "코드 문제인지 인프라 문제인지" 구분이 어렵습니다. 로컬에서 되는 걸 확인해 두면 AWS에서의 문제는 인프라 쪽이라고 좁힐 수 있습니다.

⌨️ **명령**
```bash
cd ~/kkn-board-api
docker compose down -v                 # DB 초기화 (테넌트 권한 스크립트 실행용)
docker compose up -d --build
docker compose logs -f kkn-board-api   # "Started BoardbackApplication" 나오면 Ctrl+C

curl localhost:8080/actuator/health/readiness        # {"status":"UP"}
curl localhost:8080/api/board                        # []
curl -H "Host: a.localhost" localhost:8080/api/board # board_a 스키마

cd ~/kkn-board-web && npm install && npm start      # http://localhost:3000 에서 글쓰기
```

✅ **확인**
- 헬스체크 `UP`, 글쓰기 후 목록에 보임
- 로그에 `Flyway tenant schema=board_a migrations applied=1`

🧯 **막히면**
| 증상 | 원인 → 해결 |
|---|---|
| `Access denied for user 'board'` | 예전 DB 볼륨 → `docker compose down -v` 후 다시 |
| `CREATE DATABASE ... denied` | 권한 스크립트가 안 돎 → 위와 같음 |
| 컴파일 에러 | 코드 문제 → 에러 메시지 공유 |

---

## 2단계. AWS 계정 안전하게 준비

🎯 **목표:** 해킹·요금 폭탄 없이 AWS를 쓸 수 있는 계정 상태를 만듭니다.

🤔 **왜?** 루트 계정(가입한 이메일)은 모든 권한이 있어서 털리면 끝입니다. 일상 작업은 별도 사용자로 하고, 예상 밖 요금은 알림으로 바로 알아야 합니다.

⌨️ **할 일 (AWS 콘솔)**
1. **루트 계정 MFA 켜기** — 오른쪽 위 계정 이름 → 보안 자격 증명 → MFA 할당
2. **IAM Identity Center(SSO)로 작업용 사용자 만들기** — 권한 세트 `AdministratorAccess` (공부용)
3. **AWS Budgets** → 월 예산(예: $50) + 80% 도달 시 이메일 알림
4. 오른쪽 위 리전을 **서울(ap-northeast-2)** 로

✅ **확인:** 루트 계정은 이제 로그인할 일이 없어야 합니다.

---

## 3단계. 도구 설치

🎯 **목표:** 맥에서 AWS·쿠버네티스를 다룰 도구를 준비합니다.

| 도구 | 역할 |
|---|---|
| `terraform` (1.11 이상) | 인프라 코드 실행 |
| `aws` (CLI v2) | AWS 로그인·명령 |
| `kubectl` | 쿠버네티스 조작 |

⌨️ **명령**
```bash
brew install terraform awscli kubectl
terraform version      # 1.11 이상인지 확인 (write-only 비밀번호 기능에 필요)

aws configure sso      # 2단계에서 만든 SSO 사용자로 로그인 (프로필 이름 예: kkn)
export AWS_PROFILE=kkn
aws sts get-caller-identity   # 내 계정 ID가 나오면 성공
```

🤔 **왜 SSO?** 액세스 키(영구 비밀번호 같은 것)를 맥에 저장하지 않고, 몇 시간짜리 임시 로그인으로 작업합니다. 이 프로젝트가 GitHub Actions에서 OIDC를 쓰는 것과 같은 원리입니다.

🧯 **막히면:** `ExpiredToken` → `aws sso login --profile kkn`

---

## 4단계. Terraform state 보관함 만들기

🎯 **목표:** Terraform이 "무엇을 만들었는지" 기록하는 파일(state)을 안전한 S3에 보관합니다.

🤔 **왜?** state를 맥에만 두면 맥이 고장 나거나 지워지면 Terraform이 자기가 만든 걸 잊어버립니다. S3에 두면 버전 관리·암호화가 되고, 여러 명이 동시에 고치는 것도 막아 줍니다(lock).

⌨️ **명령**
```bash
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
BUCKET=kkn-board-tfstate-$ACCOUNT_ID
aws s3api create-bucket --bucket $BUCKET --region ap-northeast-2 \
  --create-bucket-configuration LocationConstraint=ap-northeast-2
aws s3api put-bucket-versioning --bucket $BUCKET --versioning-configuration Status=Enabled
aws s3api put-public-access-block --bucket $BUCKET \
  --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
echo $BUCKET
```
그다음 `infra/terraform/backend.tf` 의 주석(`#`)을 풀고 `bucket` 에 위 이름을 넣습니다.

✅ **확인:** S3 콘솔에 버킷이 보이고, 퍼블릭 액세스 차단 "켜짐".

---

## 5단계. 설정값 작성 (tfvars)

🎯 **목표:** 내 환경에 맞는 값을 정합니다.

⌨️ **명령**
```bash
cd ~/kkn-board-api/infra/terraform
cp terraform.tfvars.example terraform.tfvars    # Git 제외 파일
curl -s ifconfig.me                             # 내 공인 IP
```

`terraform.tfvars` 공부용 추천값:
```hcl
admin_cidrs            = ["<내 IP>/32"]  # kubectl 접속을 내 IP만 허용
db_multi_az            = false           # 공부용: 비용 절반 (운영은 true)
db_deletion_protection = false           # 공부용: 나중에 지울 수 있게 (운영은 true)
alarm_email            = "내이메일"
domain_names           = []              # 도메인은 11단계에서
hosted_zone_id         = ""
```

🤔 **왜 이 값?** `admin_cidrs`를 `0.0.0.0/0`으로 두면 전 세계에서 쿠버네티스 API에 접속 시도를 할 수 있습니다. 인증이 있어도 문은 좁힐수록 좋습니다.

---

## 6단계. terraform plan → apply  💰

🎯 **목표:** VPC·EKS·RDS·ECR·S3·CloudFront·WAF·ArgoCD 등을 한 번에 만듭니다.

⌨️ **명령**
```bash
terraform init      # 모듈·프로바이더 내려받기
terraform plan      # 무엇이 만들어질지 미리보기 (아직 아무것도 안 만들어짐)
```

**plan 결과 읽는 법**
- 마지막 줄 `Plan: N to add, 0 to change, 0 to destroy` — 처음엔 add만 있어야 정상
- `aws_db_instance.main`, `module.eks...`, `aws_cloudfront_distribution.web` 이 목록에 있는지
- `password` 같은 값이 화면에 안 보이는지 (write-only라 안 보여야 정상)

```bash
terraform apply     # yes 입력 → 20~30분
```

✅ **확인**
```bash
terraform output                 # cluster_name, ecr_repository_url, site_url ...
$(terraform output -raw configure_kubectl)
kubectl get ns                   # argocd, external-secrets 가 보이면 OK
```

🧯 **막히면**
| 증상 | 해결 |
|---|---|
| `Unsupported argument` / `Invalid block` | 모듈 버전 차이 → 메시지 공유 (코드 수정 필요) |
| `AccessDenied` | SSO 권한 확인, `aws sts get-caller-identity` |
| helm_release 실패 | 클러스터가 막 생겨서 → `terraform apply` 한 번 더 |
| 중간에 끊김 | 다시 `terraform apply` — 이미 만든 건 건너뜀 (state 덕분) |

---

## 7단계. bootstrap.sh — 클러스터 초기 설정

🎯 **목표:** Terraform 밖에서 해야 하는 클러스터 설정을 하고, CloudFront를 API에 연결합니다.

🤔 **왜 Terraform으로 안 하나?** 내부 ALB는 Terraform이 아니라 **쿠버네티스 Gateway 컨트롤러**가 만듭니다. 그래서 "클러스터 설정 → ALB 생성 기다림 → 그 ALB를 CloudFront에 연결(2차 apply)" 순서가 필요합니다.

⌨️ **명령**
```bash
cd ~/kkn-board-api
./infra/scripts/bootstrap.sh
```

스크립트가 하는 일:
| 순서 | 내용 | 확인 명령 |
|---|---|---|
| 1 | kubectl 연결 | `kubectl get ns` |
| 2 | Gateway API 켜기 | `kubectl get crd \| grep gateway` |
| 3 | GatewayClass · 내부 ALB Gateway · SecretStore | `kubectl get gatewayclass,gateway -A` |
| 4 | ArgoCD 등록 (공용 Secret + 테넌트 ApplicationSet) | `kubectl -n argocd get applicationset,applications` |
| 5 | ALB 주소 → CloudFront `/api` 연결 (terraform 2차 apply) | `terraform -chdir=infra/terraform output site_url` |

✅ **확인:** 마지막에 `site_url` 과 `github_variables` 가 출력됨 → 8단계에서 씀

🧯 **막히면**
| 증상 | 해결 |
|---|---|
| `ALB 생성 대기...` 가 10분 넘게 반복 | `kubectl -n kkn-board describe gateway kkn-board-gateway` 의 Events 확인 |
| `no matches for kind ExternalSecret` | External Secrets 설치 대기 → 1분 후 재실행 |

---

## 8단계. GitHub Variables 등록

🎯 **목표:** GitHub Actions가 어느 AWS 역할·저장소로 배포할지 알려 줍니다.

🤔 **왜 Secrets가 아니라 Variables?** 등록하는 값은 **역할 이름(ARN)·버킷 이름**이지 비밀번호가 아닙니다. 실제 권한은 OIDC로 실행 때마다 임시로 받습니다. 그래서 GitHub에 AWS 키를 저장할 필요가 없습니다.

⌨️ **명령**
```bash
terraform -chdir=infra/terraform output github_variables
```
각 레포 → **Settings → Secrets and variables → Actions → Variables 탭 → New repository variable**

| 레포 | 이름 | 값 |
|---|---|---|
| kkn-board-api | `AWS_ROLE_ARN` | 출력값 |
| kkn-board-api | `ECR_REGISTRY` | 출력값 |
| kkn-board-web | `AWS_ROLE_ARN` | 출력값 |
| kkn-board-web | `S3_BUCKET` | 출력값 |
| kkn-board-web | `CLOUDFRONT_DISTRIBUTION_ID` | 출력값 |

---

## 9단계. 첫 배포 — PR 머지

🎯 **목표:** `main`에 머지하면 자동으로 빌드·배포되는 흐름을 처음으로 돌립니다.

```mermaid
flowchart LR
    M["PR 머지"] --> CD["cd.yml<br/>이미지 빌드"] --> ECR[("ECR")]
    CD --> TAG["values-prod.yaml 태그 커밋"] --> ARGO["ArgoCD ApplicationSet"] --> EKS["모든 테넌트 Pod 교체"]
```

⌨️ **할 일**
1. 백엔드 PR #3 머지 → **Actions 탭**에서 `cd` 워크플로 진행 확인 (5~10분, 멀티 아키텍처 빌드)
2. `deploy: kkn-board-api <해시>` 커밋이 자동으로 생기는지 확인
3. 배포 지켜보기
   ```bash
   kubectl -n argocd get applications            # kkn-board-shared, kkn-board-api-main
   kubectl -n kkn-board get pods -L kkn-board/tenant -w
   kubectl -n kkn-board get externalsecret       # STATUS SecretSynced
   ```
4. 프론트 PR #3 머지 → `deploy` 워크플로 → S3 업로드

🤔 **처음에 Pod가 `ImagePullBackOff` 인 이유:** `deploy/values-prod.yaml` 의 이미지가 처음엔 `REGISTRY/...:initial`(가짜)입니다. cd.yml이 진짜 ECR 주소·태그로 바꿔 커밋하면 ArgoCD가 다시 배포해서 해결됩니다.

**ArgoCD 화면 보기**
```bash
kubectl -n argocd port-forward svc/argocd-server 8443:443
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo
# https://localhost:8443 → admin / 위 비밀번호 (로그인 후 바꾸기)
```

---

## 10단계. 동작 확인

⌨️ **명령**
```bash
URL=$(terraform -chdir=infra/terraform output -raw site_url)
curl -I $URL                  # 200 (화면, S3)
curl $URL/api/board           # [] (API, CloudFront → 내부 ALB → Pod → RDS)
kubectl -n kkn-board get hpa  # TARGETS 에 CPU % 표시되면 metrics-server 정상
```

✅ **체크리스트**
- [ ] 브라우저로 `$URL` 접속 → 글쓰기 → 목록에 보임
- [ ] `/read-board/1` 에서 새로고침해도 화면 유지 (CloudFront Function)
- [ ] ALB 주소로 직접 접속 안 됨 (내부 ALB라 정상)
- [ ] CloudWatch → Container Insights 에 kkn-board 보임
- [ ] 알람 이메일 구독 확인 메일 승인

🧯 **막히면**
| 증상 | 확인할 곳 |
|---|---|
| `/api` 502·504 | `kubectl -n kkn-board get pods`, `kubectl logs`, TargetGroup 헬스체크 |
| Pod `CrashLoopBackOff` | `kubectl logs <pod> --previous` — 대부분 DB 접속 정보 |
| ExternalSecret `SecretSyncedError` | Pod Identity 연결, Secrets Manager 이름 |
| 화면은 되는데 글쓰기 403 | CORS → `CORS_ALLOWED_ORIGINS` |

---

## 11단계. 도메인 · 테넌트 추가 (선택)

🎯 **목표:** `a.board.example.com` 같은 도메인을 붙이고, 그 테넌트에 **전용 Pod·노드**를 줍니다.

1. Route 53에서 도메인 구매 또는 호스팅 영역 생성 → `hosted_zone_id`
2. `terraform.tfvars`
   ```hcl
   domain_names   = ["board.example.com", "a.board.example.com"]
   hosted_zone_id = "Z0123..."
   ```
   → `terraform apply` (인증서 발급·DNS 검증 5~30분)
3. 테넌트 값 파일 만들기
   ```bash
   cp deploy/tenants/a.yaml.example deploy/tenants/a.yaml   # host 를 내 도메인으로
   git checkout -b tenant-a && git add deploy/tenants/a.yaml && git commit -m "tenant: a" && git push
   ```
   → PR 머지
4. ArgoCD가 `kkn-board-api-a` 생성 → 전용 NodePool에 노드가 생기고 Pod 2개 → 앱이 `board_a` 스키마 자동 생성

✅ **확인**
```bash
kubectl -n argocd get applications                        # kkn-board-api-a 추가
kubectl get nodepool                                      # kkn-board-api-a
kubectl get nodes -L kkn-board/tenant                     # a 전용 노드
kubectl -n kkn-board get pods -o wide -L kkn-board/tenant # a Pod가 a 노드에만
curl https://a.board.example.com/api/board
```

**확장 실험 (공부용)**
```bash
kubectl -n kkn-board run load --rm -it --image=busybox -- \
  sh -c 'while true; do wget -qO- --header "Host: a.board.example.com" http://kkn-board-api-a:8080/api/board >/dev/null; done'
kubectl -n kkn-board get hpa -w        # a 의 TARGETS 상승 → REPLICAS 증가
kubectl get nodes -L kkn-board/tenant -w   # a 노드만 증가, main 은 그대로
```
> 테넌트를 없애려면 `deploy/tenants/a.yaml` 을 지우고 머지 → Pod·노드풀 정리. **스키마 데이터는 남습니다** (실수 방지).

## 12단계. 운영하기

| 하고 싶은 것 | 방법 |
|---|---|
| 새 버전 배포 | PR 머지 → 자동 |
| **되돌리기** | `deploy/values-prod.yaml` 의 `tag` 를 이전 값으로 되돌리는 커밋 → 전 테넌트 자동 반영 |
| 테넌트 하나만 Pod 수 조정 | `deploy/tenants/<테넌트>.yaml` 의 `replicas` 수정 → 머지 |
| 큰 테넌트를 전용 노드로 | 그 테넌트 파일의 `nodePool.enabled: true` → 머지 |
| 로그 보기 | `kubectl -n kkn-board logs deploy/kkn-board-api-main -f` 또는 CloudWatch Logs |
| DB 직접 보기 (RDS는 인터넷 차단) | `kubectl run -it --rm mysql --image=mysql:8.0 -n kkn-board -- mysql -h <rds_endpoint 의 호스트> -u board_admin -p` (비밀번호는 Secrets Manager 콘솔) |
| DB 비밀번호 교체 | `db_password_version` 1 올림 → `terraform apply` → `kubectl -n kkn-board rollout restart deploy -l app=kkn-board-api` |
| Pod 수 보기 | `kubectl -n kkn-board get hpa,pods` |
| 노드 보기 | `kubectl get nodes -L kubernetes.io/arch,topology.kubernetes.io/zone` (arm64 선호·AZ 분산 확인) |

---

## 13단계. 정리 · 삭제 💸

🎯 **목표:** 요금이 더 나가지 않게 전부 지웁니다.

🤔 **왜 순서가 중요?** 내부 ALB는 쿠버네티스가 만든 것이라 Terraform이 모릅니다. 먼저 쿠버네티스에서 지우지 않으면 VPC 삭제가 "사용 중"으로 멈춥니다.

⌨️ **명령**
```bash
cd ~/kkn-board-api
./infra/scripts/teardown.sh
```
스크립트가 하는 일: (확인 문구 `delete` 입력) → ArgoCD 앱 삭제(테넌트 Pod·노드풀 정리) → Gateway(ALB) 삭제 → S3 버킷 비우기 → `terraform destroy`

남는 것 (직접 확인):
- state 버킷 `kkn-board-tfstate-...` (다음에 다시 쓰려면 유지)
- RDS 최종 스냅샷 `kkn-board-prod-mysql-final` (보관 비용 소액, 필요 없으면 콘솔에서 삭제)
- Secrets Manager 비밀 (7일 뒤 자동 삭제)

---

## 🧭 단계별 개념 연결

| 단계 | 같이 보면 좋은 STUDY.md |
|---|---|
| 2·3 | 9장 비밀 관리 (SSO · OIDC) |
| 4·5·6 | 10장 Terraform |
| 6 | 6장 VPC · 7장 EKS · 8장 RDS |
| 7 | 4장 Gateway API · 10장 2단계 적용 |
| 8·9 | 11장 CI/CD · GitOps |
| 10 | 3장 프로브 · HPA |
| 0·11 | 17장 멀티테넌트 · 18장 테넌트별 배포 |
| 12 | 12장 앱 운영 준비 · 13장 모니터링 |
