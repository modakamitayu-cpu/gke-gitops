# GKE GitOps assessment

Lab: existing billed GCP project, zonal GKE Standard private nodes, public control plane restricted to your IP, Artifact Registry, GitHub OIDC, Argo CD, Python API. ClusterIP by default to avoid a public endpoint and load balancer cost. Not production HA. Terraform apply runs locally; CI validates infrastructure and releases application. No cloud keys in GitHub.

## 1. Prerequisites
Install gcloud, gke-gcloud-auth-plugin, terraform >=1.6, kubectl, git, gh, Docker, Python 3.13 on Linux/WSL. Use a dedicated billed project and an administrator authorized to create APIs, networking, IAM, GKE and registry resources. Public GitHub repo on main for this lab; private repo needs separate Argo CD read credentials. Avoid exposing state or secrets.

## 2. Bootstrap
From repository root, create an empty public GitHub repository, then:
```bash
export PROJECT_ID=your-billed-project-id
export REGION=asia-south1
export ZONE=asia-south1-a
export GITHUB_REPO=owner/gke-gitops
export STATE_BUCKET="${PROJECT_ID}-gitops-tfstate"
gcloud auth login
gcloud auth application-default login
gcloud config set project "$PROJECT_ID"
gcloud services enable serviceusage.googleapis.com storage.googleapis.com
gcloud storage buckets create "gs://$STATE_BUCKET" --location="$REGION" --uniform-bucket-level-access --public-access-prevention
gcloud storage buckets update "gs://$STATE_BUCKET" --versioning
gh auth login
REPO_ID=$(gh api "repos/$GITHUB_REPO" --jq .id)
ADMIN_IP=$(curl -fsS https://api.ipify.org)
cat > infra/terraform.tfvars <<VARS
project_id = "$PROJECT_ID"
region = "$REGION"
zone = "$ZONE"
github_repo = "$GITHUB_REPO"
github_repo_id = "$REPO_ID"
admin_cidr = "$ADMIN_IP/32"
VARS
terraform -chdir=infra init -backend-config="bucket=$STATE_BUCKET" -backend-config="prefix=gke"
terraform -chdir=infra fmt
terraform -chdir=infra validate
terraform -chdir=infra plan -out=lab.tfplan
terraform -chdir=infra apply lab.tfplan
./scripts/configure-github.sh
```
In GitHub Settings > Actions > General, permit the workflow token to write contents where organization policy allows. This lab uses direct bot commits to main; branch protection that blocks bot pushes needs a PR-based promotion workflow instead. Push only after variables are configured:
```bash
git init -b main
git add .
git commit -m 'Initial GKE GitOps project'
git remote add origin "https://github.com/$GITHUB_REPO.git"
git push -u origin main
gh run list --repo "$GITHUB_REPO"
```
Wait for successful CI; verify gitops/kustomization.yaml contains real digest. IAM federation propagation may require rerunning failed workflow. If Trivy blocks, update base image and retry; do not bypass gate. Unfixed CVEs are excluded in this lab policy.

## 3. Argo CD
Choose a supported release from https://github.com/argoproj/argo-cd/releases (pin exact tag). Then:
```bash
gcloud container clusters get-credentials gitops-gke --zone "$ZONE" --project "$PROJECT_ID"
kubectl get nodes
export ARGOCD_VERSION=vX.Y.Z # replace before running
./scripts/bootstrap-argocd.sh
kubectl -n argocd get applications
kubectl -n demo rollout status deployment/demo --timeout=300s
kubectl -n demo get pods,svc
```
Argo CD UI: `kubectl -n argocd port-forward svc/argocd-server 8443:443`; open https://localhost:8443. Initial admin password: `kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo`. Change initial password; do not expose UI publicly.

## 4. Test
```bash
kubectl -n demo port-forward svc/demo 8080:80
# separate terminal
curl http://localhost:8080/
curl http://localhost:8080/healthz
```
Optional public HTTP demo: change service type to LoadBalancer in Git, commit and push, wait for Argo sync, then `kubectl -n demo get svc demo`. Public HTTP is not production TLS; do not send sensitive information. Return to ClusterIP after testing.

## 5. Release and rollback
Modify app/server.py and push to main. CI tests, builds, scans, authenticates, pushes immutable tag, resolves digest and commits desired state. Argo polls Git and applies changes; GKE pulls with node identity. Git revert the bot's deployment commit and push (after pulling main); Argo reconciles to previous digest. Keep rollback images. For troubleshooting inspect `kubectl -n demo describe pod POD`, `kubectl -n demo logs deployment/demo`, `kubectl -n argocd logs deployment/argocd-repo-server`, and `kubectl -n argocd get application demo -o yaml`. Cloud Logging and Monitoring are GKE integrated by default; check console for actual configuration.

## 6. Cleanup
Stop port forwards. Delete Application, then demo namespace to remove any LoadBalancer before cluster destruction. Inspect and approve Terraform destroy:
```bash
kubectl -n argocd delete application demo
kubectl delete namespace demo --wait=true
terraform -chdir=infra plan -destroy -out=destroy.tfplan
terraform -chdir=infra apply destroy.tfplan
```
Registry images are deleted with repository. State bucket remains intentionally; archive state securely and delete bucket including versions only if no longer needed. APIs remain enabled. Check GCP billing and residual resources. Deleted workload identity pool IDs may be reserved during soft deletion; use a new ID if recreating before permanent deletion. There is no free-running guarantee; nodes, disks, NAT, images, logs and optional load balancer can cost money.

## Design notes
Single zone and one initial worker for cost, two app replicas do not provide zone-level availability. Production: regional multi-zone pool, private management access, HTTPS Gateway, protected branches/PR promotion, pinned action SHAs and base digests, remote state access controls, alerting, backups, HPA, PDB, policies and separate environments. GitHub OIDC is distinct from GKE workload identity. App has no GCP API permissions. CI has registry writer only, no cluster access. Terraform validation workflow is not an apply pipeline.

References: https://cloud.google.com/iam/docs/workload-identity-federation-with-deployment-pipelines ; https://github.com/google-github-actions/auth ; https://argo-cd.readthedocs.io/en/stable/
