# Terraform — AWS Infrastructure

This directory contains shared AWS infrastructure guidance and Terraform
modules. Each module has independent Terraform state and can be managed from
its own directory. GitHub Actions workflows also orchestrate the AWS modules
for application deployment and teardown.

## AWS credentials

Before using the AWS CLI or Terraform, configure credentials for the AWS
account where you want to create resources:

```sh
export AWS_ACCESS_KEY_ID="<your-access-key-id>"
export AWS_SECRET_ACCESS_KEY="<your-secret-access-key>"
export AWS_DEFAULT_REGION="eu-central-1"
```

## Terraform state bucket

The Terraform modules store remote state in the S3 bucket
`eduway2026-tfstate-bucket` in `eu-central-1`. Create the bucket before
initializing a module that uses it:

```sh
aws s3api create-bucket \
  --bucket eduway2026-tfstate-bucket \
  --region eu-central-1 \
  --create-bucket-configuration LocationConstraint=eu-central-1 \
  --tagging 'TagSet=[{Key=Project,Value=EduWay2026},{Key=Purpose,Value=TerraformState},{Key=Environment,Value=Shared},{Key=ManagedBy,Value=Terraform}]'
```

Apply the tags:

```sh
aws s3api put-bucket-tagging \
  --bucket eduway2026-tfstate-bucket \
  --region eu-central-1 \
  --tagging 'TagSet=[{Key=Project,Value=EduWay2026},{Key=Purpose,Value=TerraformState},{Key=Environment,Value=Shared},{Key=ManagedBy,Value=Terraform}]'
```

> **Warning:** Do not delete this bucket until all infrastructure managed with
> its state has been destroyed. Terraform needs the stored state to manage and
> destroy that infrastructure.

After destroying the infrastructure, delete the bucket by first removing its
objects and then deleting the bucket:

```sh
aws s3 rm s3://eduway2026-tfstate-bucket --recursive --region eu-central-1
aws s3api delete-bucket \
  --bucket eduway2026-tfstate-bucket \
  --region eu-central-1
```

Deleting the objects permanently removes any Terraform state stored in the
bucket.

## Terraform modules

Terraform modules are located under [`modules/`](modules/). Initialize and run
Terraform from the directory of the module you want to use. Each module's
README contains its configuration and usage instructions.

### ECR repositories

[`modules/ecr/`](modules/ecr/) creates Amazon ECR repositories for EduWay
container images, including the backend, frontend, and database seeder
repositories.

See [`modules/ecr/README.md`](modules/ecr/README.md) for prerequisites,
configuration, provisioning, and instructions for pushing images.

### Network

[`modules/network/`](modules/network/) provisions a VPC, subnet, internet
gateway, route table, and configurable security group for EduWay.

See [`modules/network/README.md`](modules/network/README.md) for configuration
and usage instructions.

### EC2 key pair

[`modules/keypair/`](modules/keypair/) registers an existing public SSH key as an
Amazon EC2 key pair for EduWay.

See [`modules/keypair/README.md`](modules/keypair/README.md) for prerequisites,
configuration, provisioning, and destruction instructions.

### Elastic IP and DNS record

[`modules/eip/`](modules/eip/) allocates an Elastic IP and creates a configurable
A record in an existing public Route 53 hosted zone.

See [`modules/eip/README.md`](modules/eip/README.md) for configuration,
provisioning, DNS setup, and destruction instructions.

### EC2 instance

[`modules/ec2/`](modules/ec2/) creates an EduWay EC2 instance and associates it
with the Elastic IP provisioned by the EIP module. On first boot, EC2 user data
installs Docker, retrieves the database password from Secrets Manager, pulls
the backend, frontend, and database seeder images from ECR, and starts the
Compose stack. The current deployment serves HTTP; HTTPS/TLS termination is
not configured yet. See the module README for its inputs, secret format, and
bootstrap behavior.

See [`modules/ec2/README.md`](modules/ec2/README.md) for configuration,
provisioning, and destruction instructions.

### GitHub Actions deployment and teardown

The manual **Deploy EduWay AWS Infrastructure** workflow provisions the
keypair, network, EIP/DNS record, and EC2 application host. Before running it:

1. Create the Terraform state bucket described above.
2. Create the ECR repositories and publish the backend, frontend, and database
   seeder images with the `1.0.0` tags expected by the EC2 Compose file.
3. Create the database password secret in AWS Secrets Manager. Its `SecretString`
   must be the base64-encoded password expected by the EC2 bootstrap.
4. Configure these GitHub repository secrets: `AWS_ACCESS_KEY_ID`,
   `AWS_SECRET_ACCESS_KEY`, `AWS_DEFAULT_REGION`, and `DB_PW_SECRET`. The last
   value is the database secret's name or ARN, not its password.
5. Configure the GitHub repository variables `APP_NAME` and `DOMAIN_NAME`.
   They must match the EIP settings; together they form the public app hostname.

The workflow applies `keypair`, `network`, and `eip` before `ec2`. The network
module disables inbound HTTP by default, and the workflow does not override
that setting. Since the current EC2 proxy serves HTTP on port 80, the manually
added inbound HTTP rule is not managed by Terraform. Configure and pass the
network ingress setting through the workflow for repeatable deployments. The
current setup does not provide HTTPS/TLS termination.

The manual **Destroy EduWay AWS Infrastructure** workflow destroys EC2 first,
then removes the keypair, network, EIP, and DNS record. It does not delete the
ECR repositories or the database password secret. Review the workflow and its
target branch before running it; each module retains its Terraform state in the
shared S3 bucket.

### SSH key secrets

[`modules/secrets/`](modules/secrets/) stores an existing SSH private and public
key in separate AWS Secrets Manager secrets, each with a unique `Name` tag
value. This module uses local Terraform state and immediately deletes the
secrets when destroyed.

See [`modules/secrets/README.md`](modules/secrets/README.md) for configuration,
provisioning, state handling, and retrieval instructions.

As additional modules are added under `modules/`, add a section here describing
each module and linking to its README.
