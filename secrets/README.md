# EduWay Secret Management

This tool generates a random password for the EduWay PostgreSQL database and
stores it as a Base64-encoded `SecretString` in AWS Secrets Manager.

The tool does not configure or update the PostgreSQL server. Each run generates
a new password and creates a new version of the secret value. Previous versions
are preserved in Secrets Manager.

## Build the image

Run from the repository root:

```sh
docker build -t eduway-secrets -f secrets/Dockerfile secrets
```

## Run the tool

Pass AWS credentials and the default region into the container at runtime:

```sh
docker run --rm \
  -e AWS_ACCESS_KEY_ID \
  -e AWS_SECRET_ACCESS_KEY \
  -e AWS_DEFAULT_REGION \
  eduway-secrets
```

The tool checks that these variables are present, verifies the AWS identity
with STS, then generates and stores the password. It does not print the
password by default.

The AWS identity needs permission to call:

- `sts:GetCallerIdentity`
- `secretsmanager:CreateSecret`
- `secretsmanager:PutSecretValue`

## Secret details

- Name: `eduway2026_db_password`
- Description: `EduWay PostgreSQL database password`
- Tags: `Project=EduWay2026`, `Purpose=DatabaseCredentials`,
  `Environment=Shared`, `ManagedBy=EduWaySecretsTool`, and
  `Name=eduway2026_db_password`
- Value: Base64-encoded password stored in `SecretString`

The value returned by Secrets Manager must be Base64-decoded before using it
as the PostgreSQL password. Base64 preserves the stored representation; it is
not encryption.

## Retrieve the secret

Retrieve the stored Base64 string with the AWS CLI:

```sh
aws secretsmanager get-secret-value \
  --secret-id eduway2026_db_password \
  --query SecretString \
  --output text
```

Decode the returned value before supplying it to PostgreSQL. Treat both the
encoded and decoded values as sensitive.

## Delete the secret

To permanently delete the secret immediately, run:

```sh
aws secretsmanager delete-secret \
  --secret-id eduway2026_db_password \
  --force-delete-without-recovery
```

The `--force-delete-without-recovery` option deletes the secret without a
recovery window. Use this only when you intend to permanently remove the
secret and all its versions.

## Password printing

Password printing is disabled by default in `py/manage_secrets.py`. The
`print_db_password` setting can be temporarily changed to `True` for local
verification. Keep it `False` for normal use, and do not share or commit
printed passwords.
