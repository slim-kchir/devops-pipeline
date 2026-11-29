# devops-pipeline

A small Python API taken step by step from code to cloud: tests, Docker image,
CI/CD, container registry, Kubernetes deployment, security scanning and
infrastructure as code.

[![CI](https://github.com/slim-kchir/devops-pipeline/actions/workflows/ci.yml/badge.svg)](https://github.com/slim-kchir/devops-pipeline/actions/workflows/ci.yml)

## Roadmap

- [x] **1. API**: FastAPI with `/health` and `/version` endpoints + pytest tests
- [x] **2. Docker**: slim image, non-root user, healthcheck, no `pip` in the final image
- [x] **3. GitHub Actions CI**: lint (ruff) → tests (pytest) → Docker build → smoke test
- [x] **3b. Registry**: image published to GitHub Container Registry (`ghcr.io`)
- [x] **4. Terraform**: AWS infrastructure as code (`infra/`), validated by the CI
- [x] **5. Kubernetes**: deployment to an ephemeral `kind` cluster in the CI (2 replicas, probes, free)
- [x] **6. Security**: Trivy image scan in the CI, blocks on fixable CRITICAL vulnerabilities
- [ ] **7. AWS (optional, paid)**: `terraform apply` from a local machine (see [Deploy to AWS](#deploy-to-aws))

The `main` branch is protected: all 5 CI checks must pass before a pull request
can be merged.

## Run locally (without Docker)

```bash
python -m venv .venv
source .venv/bin/activate        # Windows: .venv\Scripts\activate
pip install -r requirements-dev.txt

ruff check . && ruff format --check .   # lint
pytest -v                               # tests
uvicorn app.main:app --reload           # http://localhost:8000/health
```

## Run with Docker

```bash
docker build -t devops-pipeline .
docker run -d --name api -p 8000:8000 devops-pipeline
curl http://localhost:8000/health        # {"status":"ok"}
docker ps                                # STATUS column: (healthy) after ~30 s
curl http://localhost:8000/version       # {"version":"dev"}
docker rm -f api
```

Or with a single Docker Compose command:

```bash
docker compose up --build -d   # http://localhost:8000/version -> {"version":"local"}
docker compose down
```

## CI

`.github/workflows/ci.yml` runs on every push to `main` and on every pull request:

1. **lint-and-test**: installs dependencies, runs `ruff` then `pytest`.
2. **docker** (only if step 1 passes): builds the image, starts the container
   and checks that `/health` responds.
3. **terraform** (in parallel): `terraform fmt -check` then `terraform validate`
   on `infra/`, without an AWS account.
4. **kubernetes**: deploys the image to a throwaway kind cluster (see below).
5. **securite**: scans the image with Trivy (see [Security](#security)).
6. **Publish** (only after a push to `main`, never from a PR): pushes the image
   to `ghcr.io/slim-kchir/devops-pipeline` with two tags, `latest` and
   `sha-<commit>` (to know exactly which code is running).

## Kubernetes (in the CI, free)

The `kubernetes` job creates a throwaway [kind](https://kind.sigs.k8s.io/)
cluster, loads the image into it and applies `k8s/`:

- `k8s/deployment.yaml`: 2 replicas, `readinessProbe` (a pod only receives
  traffic once `/health` responds) and `livenessProbe` (Kubernetes restarts the
  container if it stops responding), CPU/memory limits, non-root, read-only
  root filesystem.
- `k8s/service.yaml`: stable address that load-balances traffic across the pods.

The CI waits until the deployment is ready (`kubectl rollout status`), then
calls `/health` and `/version` through the Service.

Locally (with Docker and kind installed):

```bash
docker build -t devops-pipeline:ci .
kind create cluster --name dev
kind load docker-image devops-pipeline:ci --name dev
kubectl apply -f k8s/
kubectl rollout status deployment/devops-pipeline
kubectl port-forward service/devops-pipeline 8080:80   # http://localhost:8080/health
kind delete cluster --name dev
```

## Security

The `securite` job scans the image with [Trivy](https://trivy.dev/), using the
official `aquasec/trivy` Docker image with a pinned version:

- a **full report** of HIGH and CRITICAL vulnerabilities, for information only;
- a **blocking scan** that fails the CI only on CRITICAL vulnerabilities that
  already have a fix. Blocking on everything would keep the CI red because of
  issues nobody can fix yet, and a permanently red CI ends up being ignored.

Removing `pip` from the final image (it is only needed at build time) brought
the Python findings from 5 HIGH to 0.

## Pull the published image

```bash
docker pull ghcr.io/slim-kchir/devops-pipeline:latest
docker run -d -p 8000:8000 ghcr.io/slim-kchir/devops-pipeline:latest
```

The package is **public**: no `docker login` is needed to pull it. This is also
what lets AWS download it without credentials.

## Deploy to AWS

The infrastructure lives in `infra/`: an **AWS Lightsail Containers** service
(fixed price, HTTPS URL included, no network or load balancer to configure)
that runs the image published on `ghcr.io`.

> ⚠️ **This costs money** as long as the service exists: about $7/month for the
> `nano` size (check the current price on the Lightsail pricing page). Create a
> budget alert in AWS Billing before you start, and run `terraform destroy`
> when you are done.

Prerequisites: an AWS account, an IAM user (not the root account) with access
keys, the [AWS CLI](https://aws.amazon.com/cli/) and
[Terraform](https://developer.hashicorp.com/terraform/install) ≥ 1.6.

```bash
aws configure                    # paste your access keys, region: eu-west-3
cd infra
terraform init                   # downloads the AWS provider
terraform plan                   # shows what will be created (2 resources)
terraform apply                  # actually creates it, type "yes" to confirm
```

The first deployment takes about 5 minutes. Then:

```bash
terraform output health_url      # the address to test
curl "$(terraform output -raw health_url)"   # {"status":"ok"}
```

Deploy a specific version (recommended over `latest`):

```bash
terraform apply -var image=ghcr.io/slim-kchir/devops-pipeline:sha-<commit>
```

Delete everything and stop paying:

```bash
terraform destroy
```

The Terraform state (`terraform.tfstate`) stays on the local machine and is not
versioned. That is fine for a single person; in a team it is stored in an S3
bucket.

## Next steps

1. Set `scale` to 2 in `infra/variables.tf`, run `terraform plan` and read what changes (and the price).
2. Move the Terraform state to an S3 bucket (`backend "s3"`).
3. Generate an SBOM for the image and publish it with each release.
