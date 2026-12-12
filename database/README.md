# EduWay database and seed data

## Database design

`schema.sql` defines the PostgreSQL tables for users, subjects, topics,
questions, tickets, and ticket questions, including their relationships and
constraints.

The source questions are in `data/` as DOCX files. `import_questions.py`
parses these files, applies `schema.sql`, and inserts or updates the subjects,
topics, and questions. Topic metadata and answer keys are maintained in the
importer. The answer keys are currently marked as drafts and should be checked
by the authors.

## Runtime dependencies

The importer connects to PostgreSQL using the `DB_HOST`, `DB_PORT`, `DB_NAME`,
`DB_USER`, and `DB_PASSWORD` environment variables. In `compose.yaml`, the
`seed` service waits for `db` to become healthy, then runs the importer.
`backend` waits for the seed service to complete successfully.

From the repository root, start the local stack with:

```sh
docker compose up --build
```

## Container image

The Dockerfile in this directory builds the one-shot database seeder image. It
installs the Python dependencies and runs `import_questions.py` when the
container starts. The ECR repository is created by the Terraform module at
`terraform/aws/modules/ecr/`. See its
[README](../terraform/aws/modules/ecr/README.md) for provisioning instructions.

### Build the image

From the repository root, build and tag the image. Replace `1.0.0` with the
version you want to publish.

```sh
docker build \
  --platform linux/amd64 \
  -f database/Dockerfile \
  -t eduway-db-seeder:1.0.0 \
  database
```

### Configure AWS credentials

Configure credentials as described in the
[backend README](../backend/README.md#configure-aws-credentials).

### Authenticate to ECR and push

```sh
AWS_REGION="${AWS_DEFAULT_REGION:-eu-central-1}"
ECR_REPOSITORY=eduway2026dbseeder
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"

aws ecr get-login-password --region "$AWS_REGION" \
  | docker login --username AWS --password-stdin "$ECR_REGISTRY"

docker tag eduway-db-seeder:1.0.0 \
  "${ECR_REGISTRY}/${ECR_REPOSITORY}:1.0.0"

docker push "${ECR_REGISTRY}/${ECR_REPOSITORY}:1.0.0"
```

The ECR repository name must match the one configured in `terraform.tfvars`.
Replace `1.0.0` with the image version you are publishing.

## EC2 deployment

The EC2 Compose configuration pulls
`eduway2026dbseeder:1.0.0` from ECR. Publish that tag before running the manual
**Deploy EduWay AWS Infrastructure** workflow. The seeder runs once after the
database is healthy and before the backend starts. See the
[AWS Terraform guide](../terraform/aws/README.md#github-actions-deployment-and-teardown)
for deployment prerequisites and workflow order.
