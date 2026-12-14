# EduWay AWS EC2 Instance

This Terraform configuration creates one EC2 instance using the latest matching
Ubuntu 24.04 AMI, an encrypted root disk, the EduWay subnet, security group, and
key pair, and associates the Elastic IP managed by the EIP module. It also
creates an EC2-trusted IAM role and instance profile, then attaches the profile
to the instance. The role has the Amazon ECR pull-only and AWS Secrets Manager
read-only managed policies attached.

On first boot, EC2 user data installs Docker, Docker Compose, and the AWS CLI;
retrieves the AWS account ID and database password; logs in to ECR; writes the
Compose and Nginx proxy configuration; substitutes the deployment values; and
starts the application stack. The Compose setup runs PostgreSQL, the database
seeder, the FastAPI backend, and the Flutter web frontend. The frontend's Nginx
proxy forwards API requests to the backend.

The frontend Nginx proxy terminates HTTPS on port 443 using the TLS certificate
bundle retrieved from Secrets Manager during bootstrap. HTTP requests on port
80 receive a permanent redirect to the configured HTTPS hostname. The
certificate must cover `<app_name>.<domain_name>`. The bootstrap also writes
the decoded database password into `/opt/compose/docker-compose.yaml` as
plaintext; protect access to the instance and its encrypted root disk
accordingly.

## Prerequisites

- Terraform installed
- AWS credentials configured for the account where the instance should be created
- An IAM identity with permission to manage EC2 instances, EIP associations, IAM
  roles, pass the EC2 role to the instance (`iam:PassRole`), and access the S3
  Terraform state bucket
- The Terraform state bucket `eduway2026-tfstate-bucket` already created in
  `eu-central-1`
- The backend, frontend, and database seeder images pushed to ECR with the
  `1.0.0` tags used by `docker-compose.yaml`
- A Secrets Manager secret containing the base64-encoded database password in
  its `SecretString`. The EC2 instance profile retrieves and decodes this value
  during bootstrap.
- A Secrets Manager secret named `eduway2026_tls_certificate_bundle` containing
  the Base64-encoded `fullchain.pem` and `privkey.pem` values. The EC2 instance
  profile retrieves and decodes these files during bootstrap.

See [`../../README.md`](../../README.md) for AWS credentials and state bucket
setup instructions.

The network, keypair, and EIP modules must already have been applied. The EIP
module also requires the existing public Route 53 hosted zone used for its A
record. The `app_name` and `domain_name` inputs to this module must match the
values used by EIP: EC2 combines them as `<app_name>.<domain_name>` for the
frontend URL, and EIP creates the A record for that name pointing to the
Elastic IP. In the GitHub Actions workflows, these values come from the
`APP_NAME` and `DOMAIN_NAME` GitHub Actions variables.

The database password secret identifier is supplied as `db_pw_secret`. It is
the Secrets Manager name or ARN, not the password itself. When using the GitHub
Actions workflows, `DB_PW_SECRET` is a GitHub Actions secret containing this
identifier.

## Provisioning order

The `network`, `keypair`, and `eip` modules do not depend on one another, so they can
be applied in any order or at the same time. The EC2 module depends on resources
from all three and should be applied only after they are ready:

1. Apply `network`, `keypair`, and `eip` in any order or simultaneously.
2. Apply `ec2` to create the instance and associate the EIP.

The EC2 module looks up the subnet and security group created by `network`, the
key pair created by `keypair`, and the EIP created by `eip` using their EduWay
names and tags.

## Configure

From this directory, copy the example variables file if you want to override the
defaults:

```sh
cp terraform.tfvars.example terraform.tfvars
```

Set `ec2_instance_type` and `ec2_disk_size` as needed, and provide the required
`domain_name`, `app_name`, and `db_pw_secret` values. For example:

```hcl
domain_name  = "example.org"
app_name     = "exam"
db_pw_secret = "eduway/database-password"
```

Use the same domain and app name as the EIP module. Set `db_pw_secret` to the
name or ARN of the existing Secrets Manager secret. The root disk is encrypted.
`terraform.tfvars` is local configuration and is excluded from version control.

## Initialize and review

Run Terraform from this directory:

```sh
terraform init
terraform fmt -check
terraform validate
terraform plan
```

Review the plan to confirm the AMI, instance type, network resources, key pair,
Elastic IP association, disk size, IAM role, attached policies, and instance
profile. Confirm that the EIP, ECR repositories and image tags, domain name, and
database secret identifier are the intended ones before applying.

## Create the instance

If the plan is correct, apply it:

```sh
terraform apply
```

After the instance starts, cloud-init runs the bootstrap script. Check its log
at `/var/log/cloud-init-output.log` if the application stack does not start.
When bootstrap succeeds, browse to
`https://<app_name>.<domain_name>`. The security group must allow inbound
HTTPS for the site to be reachable. Allow inbound HTTP as well if clients
should be redirected from HTTP to HTTPS.

Terraform stores this module's state at
`modules/ec2/terraform.tfstate` in the shared S3 state bucket.

## Destroy the instance

Destroying this module terminates the EC2 instance, removes its EIP association,
and deletes the instance profile, its custom IAM role, and the role's policy
attachments. The Elastic IP itself remains allocated, and the EIP module's DNS
record remains in place. Confirm that the instance and role are no longer
needed before proceeding.

From this directory, inspect the destruction plan:

```sh
terraform plan -destroy
```

If the plan lists only the instance, EIP association, and IAM role you intend to
remove, destroy them:

```sh
terraform destroy
```

This leaves the shared S3 state bucket and the module's state file in place. Do
not delete the state bucket while other Terraform modules still use it.
