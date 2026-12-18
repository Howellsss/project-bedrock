# Project Bedrock

Google's Online Boutique (v0.10.7, 11 microservices) running on Amazon EKS in us-east-1. Everything in AWS is created by Terraform. Container images are built and the application is deployed by GitHub Actions, which signs in to AWS through OIDC and stores no AWS keys.

- Student ID: `altsoebar0260261`
- Repository: https://github.com/Howellsss/project-bedrock
- Store: http://k8s-onlinebo-boutique-acadca723c-155392257.us-east-1.elb.amazonaws.com

## Architecture

![Project Bedrock architecture](architecture.png)

The diagram source is `docs/architecture.svg`.

- **Network.** One VPC (10.0.0.0/16) with two public subnets (10.0.0.0/24 and 10.0.1.0/24) and two private subnets (10.0.10.0/24 and 10.0.11.0/24) across two availability zones, an internet gateway, and one NAT gateway (`project-bedrock-nat`) that gives the private subnets outbound internet access.
- **Compute.** EKS cluster `project-bedrock-cluster` (Kubernetes 1.37, authentication mode API) with the managed node group `bedrock-nodes`: 3 x t3.medium, AL2023, minimum 2, desired 3, maximum 3. Control plane logs: api, audit, authenticator.
- **Ingress.** The AWS Load Balancer Controller (Helm release `aws-load-balancer-controller`, credentials through EKS Pod Identity) creates an internet-facing Application Load Balancer from `k8s/ingress.yaml`.
- **Application.** Helm release `onlineboutique` in namespace `online-boutique`, 11 services, images pulled from ECR and tagged with the 40-character commit SHA.
- **Data.** ElastiCache for Redis `bedrock-cart-redis` (cache.t4g.micro) in subnet group `bedrock-cache-subnets`. Security group `bedrock-cache-sg` allows port 6379 from 10.0.0.0/16 only. The cart service uses it instead of the chart's in-cluster Redis.
- **Images and secrets.** 11 ECR repositories named `project-bedrock/<service>` with scan on push and a lifecycle rule that keeps the last 10 images. Secrets Manager secret `project-bedrock/cart-redis` holds the cart connection string that the deploy pipeline reads.
- **Monitoring.** Helm release `kps` (kube-prometheus-stack 96.7.0) in namespace `monitoring`: Prometheus, Alertmanager and Grafana.
- **Access and cost.** IAM role `bedrock-github-actions` trusts only this GitHub repository through the GitHub OIDC provider. IAM user `bedrock-dev-view` has ReadOnlyAccess plus an EKS view access entry. Budget `bedrock-budget` has a $20 limit and emails at 80%. Every resource is tagged `Project = barakat-2026-capstone`.
- **State.** Terraform state is in the S3 bucket `bedrock-tfstate-altsoebar0260261` with lockfile locking.

## Prerequisites

- An AWS account on a **paid** plan. The t3.medium node group is refused on the Free plan.
- Region us-east-1 and an IAM identity with administrator access for the first `terraform apply`.
- Tools (versions used for this project): Terraform 1.17.3 (the code requires 1.11 or newer, AWS provider `~> 6.0`), AWS CLI 2.44.0, kubectl 1.37.4, Helm 4.3.3 on the laptop (the pipeline pins Helm 3.17.3), Docker 29.10.2 for the emulator rehearsal.
- A GitHub repository with:
  - Actions variable `BUDGET_EMAIL` (the address that receives budget alerts).
  - An environment named `production` with a required reviewer. The Terraform apply job waits for that approval.
- The state bucket, created by hand once because Terraform cannot create its own backend:

```bash
aws s3api create-bucket --bucket bedrock-tfstate-altsoebar0260261 --region us-east-1
aws s3api put-bucket-versioning --bucket bedrock-tfstate-altsoebar0260261 --versioning-configuration Status=Enabled
aws s3api put-public-access-block --bucket bedrock-tfstate-altsoebar0260261 \
  --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
```

- Never commit AWS keys or passwords. Credentials for `bedrock-dev-view` are created outside Terraform and kept outside this repository.

## Rehearsal on the AWS Emulator

Before spending money, the Terraform was applied to the AWS Emulator running locally in Docker. The emulator accepts the same API calls as AWS but does not run workloads, so it proves the Terraform is valid and repeatable.

1. Build and start the emulator (the Dockerfile is in `emulator/`):

```bash
docker build -t aws-emulator emulator/
docker run --rm -d --name aws-emulator --memory=2g -p 127.0.0.1:9297:9297 \
  -e HOME="$HOME" -v "$HOME/.aws/emulator:$HOME/.aws/emulator" \
  aws-emulator -p 9297 --telemetry off
```

2. Point the shell at the emulator and unset real credentials first:

```bash
unset AWS_ACCESS_KEY_ID AWS_SECRET_ACCESS_KEY AWS_SESSION_TOKEN AWS_PROFILE
export AWS_ENDPOINT_URL=https://127.0.0.1:9297
export AWS_SHARED_CREDENTIALS_FILE=~/.aws/emulator/9297/emulator_credentials
export AWS_CONFIG_FILE=~/.aws/emulator/9297/config
export AWS_CA_BUNDLE=~/.aws/emulator/9297/ca.pem
export AWS_REGION=us-east-1 AWS_EC2_METADATA_DISABLED=true AWS_DISABLE_HOST_PREFIX_INJECTION=true
aws sts get-caller-identity   # must show account 000000000000
```

3. Apply twice from `terraform/`, with a local state file instead of S3:

```bash
cd terraform
export TF_DATA_DIR=.terraform-emulator
# terraform/emulator_override.tf (git-ignored) contains:
#   terraform { backend "local" { path = "emulator.tfstate" } }
terraform init
terraform apply -auto-approve -var-file=emulator.tfvars -no-color | tee ../evidence/emulator-apply.txt
terraform plan -var-file=emulator.tfvars -no-color | tee ../evidence/emulator-replan.txt
```

How the switch works: `variable "use_emulator"` defaults to `false`. When `emulator.tfvars` sets it to `true`, `providers.tf` points the ec2, eks, ecr, elasticache, iam, secretsmanager and sts endpoints at `https://127.0.0.1:9297` and sets the custom CA bundle, credentials file and skip flags. When it is `false`, all of those are unset and the provider behaves normally. AWS Budgets is not covered by the emulator, so the budget is switched off during the rehearsal.

Result: `evidence/emulator-apply.txt` is the first apply and `evidence/emulator-replan.txt` shows `No changes.` on the second run. The emulator override file and state files are git-ignored. Emulator state is lost when the container stops, so delete `emulator.tfstate` before the next rehearsal.

## Deploy

Run these from the repository root unless stated.

1. **Create the infrastructure.** Create the state bucket (see Prerequisites), then:

```bash
cd terraform
export TF_VAR_budget_email="you@example.com"   # your own address
terraform init
terraform apply
```

2. **Connect kubectl to the cluster:**

```bash
aws eks update-kubeconfig --region us-east-1 --name project-bedrock-cluster
kubectl get nodes   # 3 nodes Ready
```

3. **Install the AWS Load Balancer Controller.** The role comes from the Pod Identity association that Terraform created.

```bash
helm repo add eks https://aws.github.io/eks-charts && helm repo update
helm upgrade --install aws-load-balancer-controller eks/aws-load-balancer-controller \
  --version 3.8.0 -n kube-system \
  --set clusterName=project-bedrock-cluster \
  --set region=us-east-1 \
  --set vpcId="$(terraform -chdir=terraform output -raw vpc_id)" \
  --set serviceAccount.create=true \
  --set serviceAccount.name=aws-load-balancer-controller
```

4. **Build, push and deploy the application.** The `deploy` workflow does this (see Pipeline). It runs on every push to `main` that changes `src/`, `helm/` or `k8s/`, and it can be started by hand with the workflow's manual trigger. When it finishes, check the store:

```bash
kubectl get pods -n online-boutique   # 11 pods, 1/1 Running
curl -i http://k8s-onlinebo-boutique-acadca723c-155392257.us-east-1.elb.amazonaws.com/_healthz   # HTTP 200
```

5. **Install monitoring:**

```bash
helm upgrade --install kps oci://ghcr.io/prometheus-community/charts/kube-prometheus-stack \
  --version 96.7.0 -n monitoring --create-namespace -f monitoring/kps-values.yaml
kubectl get pods -n monitoring
```

`monitoring/kps-values.yaml` raises the Grafana liveness probe delay to 120 seconds and sets a 512Mi memory limit. Grafana is reached with `kubectl port-forward` and its admin password is read from the cluster, not stored in this repository. `evidence/grafana-boutique.png` shows the Kubernetes compute dashboard for the 11 `online-boutique` pods.

6. **Record the outputs for grading:**

```bash
cd terraform && terraform output -json > ../grading.json
```

## Pipeline

Two GitHub Actions workflows sign in to AWS by OIDC. No access keys are stored in GitHub. The role `bedrock-github-actions` only trusts tokens issued for this repository.

**`terraform.yml`** runs when `terraform/**` or the workflow file changes.
- On a pull request: `terraform fmt -check -recursive`, `terraform validate`, then `terraform plan`. The plan is posted on the pull request as a comment starting `### Terraform plan`.
- On a push to `main`: `terraform apply`. The job uses the `production` environment, so a reviewer must approve it before it runs.
- The budget alert address comes from the `BUDGET_EMAIL` Actions variable.

**`deploy.yml`** runs on a push to `main` that changes `src/**`, `helm/**` or `k8s/**`, or when started by hand. Runs do not overlap (one concurrency group).
1. **build:** a matrix of the 11 services builds each image with Docker Buildx for `linux/amd64` and pushes it to `project-bedrock/<service>` in ECR, tagged with the full commit SHA.
2. **deploy:** reads the cart connection string from Secrets Manager (masked in logs), then runs:

```bash
helm upgrade --install onlineboutique ./helm-chart -n online-boutique --create-namespace \
  -f helm/values-eks.yaml \
  --set images.repository="$ECR_PREFIX" \
  --set images.tag="$GITHUB_SHA" \
  --set cartDatabase.connectionString="$REDIS" \
  --wait --timeout 10m
```

   It then applies `k8s/ingress.yaml`, waits for the load balancer address, and calls `/_healthz` until it returns 200. The job fails if it never does.

Changes reach AWS in this order: a pull request shows the plan, merging runs the approved apply, and a change under `src/`, `helm/` or `k8s/` rebuilds and redeploys the application.

## Teardown

Do these in order. Skipping step 1 leaves the load balancer and its security groups behind, and they block VPC deletion. Do all four steps only after your grade is published, because the stack must stay running until then.

1. Delete the ingress, then wait until the load balancer is gone:

```bash
kubectl delete -f k8s/ingress.yaml
aws elbv2 describe-load-balancers --region us-east-1 --query 'LoadBalancers[].LoadBalancerName'   # repeat until it returns []
```

2. Uninstall the Helm releases:

```bash
helm uninstall kps -n monitoring
helm uninstall onlineboutique -n online-boutique
helm uninstall aws-load-balancer-controller -n kube-system
```

3. Destroy the infrastructure:

```bash
cd terraform
terraform destroy
```

4. Delete the access key of `bedrock-dev-view` if Terraform did not (if `terraform destroy` stops on that user because the key still exists, delete the key and run it again), then empty and delete the state bucket. The bucket is versioned, so every version and delete marker must be removed:

```bash
aws iam list-access-keys --user-name bedrock-dev-view
aws iam delete-access-key --user-name bedrock-dev-view --access-key-id <ACCESS_KEY_ID>

B=bedrock-tfstate-altsoebar0260261
aws s3api delete-objects --bucket $B --delete "$(aws s3api list-object-versions --bucket $B --output json --query '{Objects: Versions[].{Key:Key,VersionId:VersionId}}')"
aws s3api delete-objects --bucket $B --delete "$(aws s3api list-object-versions --bucket $B --output json --query '{Objects: DeleteMarkers[].{Key:Key,VersionId:VersionId}}')"
aws s3api delete-bucket --bucket $B --region us-east-1
```
