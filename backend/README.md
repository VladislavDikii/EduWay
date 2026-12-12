# EduWay backend

## Backend design

The backend is a Python FastAPI REST API backed by PostgreSQL. Pydantic models
validate request data, and Psycopg handles database access.

- `main.py` configures the app and provides account registration, login,
  logout, and username-change endpoints.
- `questions.py` provides question lists and answer lookups.
- `tickets.py` provides subject and topic lists, ticket creation and
  submission, and ticket history.

The API documentation is available at `/docs` while the service is running.
Authentication is an MVP: login does not create a session or token, and
user-specific ticket requests identify the user by a supplied username.

## Runtime dependencies

The backend connects to PostgreSQL using the `DB_HOST`, `DB_PORT`, `DB_NAME`,
`DB_USER`, and `DB_PASSWORD` environment variables. It requires the database
to be available, with the schema created and question data seeded before the
API is ready to serve requests.

In `compose.yaml`, `backend` depends on `db` becoming healthy and `seed`
completing successfully. The `seed` service creates the schema and loads the
question data. From the repository root, start the stack with:

```sh
docker compose up --build
```

Alternatively, start the stack in detached mode so it runs in the background:

```sh
docker compose up --build -d
```

When running the backend outside this Compose setup, configure the `DB_*`
variables and ensure the database schema and seed data are ready first.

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

## EC2 deployment

The EC2 Compose configuration pulls
`eduway2026backend:1.0.0` from this repository. Publish that tag before running
the manual **Deploy EduWay AWS Infrastructure** workflow, which starts the
application stack on EC2. The complete deployment prerequisites and workflow
order are documented in the [AWS Terraform guide](../terraform/aws/README.md#github-actions-deployment-and-teardown).
