# EduWay backend

## Backend design

The `backend` is here (Python FastAPI/application logic)

## Container image

The backend Dockerfile is in `backend/py/`. The ECR repository is created by
the Terraform module at `terraform/aws/modules/ecr/`. See its
[README](../terraform/aws/modules/ecr/README.md) for provisioning instructions.

### Build the image

From the repository root, build and tag the image. Replace `1.0.0` with the
version you want to publish.

```sh
docker build \
  --platform linux/amd64 \
  -f backend/py/Dockerfile \
  -t eduway-backend:1.0.0 \
  backend/py
```

The `linux/amd64` platform matches the architecture configured for the
repository’s EC2 instance.

### Configure AWS credentials

Before using the AWS CLI, export credentials for the account that owns the ECR
repository:

```sh
export AWS_ACCESS_KEY_ID="<your-access-key-id>"
export AWS_SECRET_ACCESS_KEY="<your-secret-access-key>"
export AWS_DEFAULT_REGION="eu-central-1"
```

Use credentials with permission to authenticate to ECR and push images.

### Authenticate to ECR and push

Set the ECR repository name to match the Terraform configuration. The commands below authenticate Docker, tag the local image, and push it to ECR.

```sh
AWS_REGION="${AWS_DEFAULT_REGION:-eu-central-1}"
ECR_REPOSITORY=eduway2026backend
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"

aws ecr get-login-password --region "$AWS_REGION" \
  | docker login --username AWS --password-stdin "$ECR_REGISTRY"

docker tag eduway-backend:1.0.0 \
  "${ECR_REGISTRY}/${ECR_REPOSITORY}:1.0.0"

docker push "${ECR_REGISTRY}/${ECR_REPOSITORY}:1.0.0"
```

The ECR repository must exist before pushing. The commands above assume that
Terraform created `eduway2026backend`; use the repository name configured in
`terraform.tfvars` if it differs.
