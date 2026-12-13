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

## Configure and run the tool

Copy `.env.example` to `.env` and add AWS credentials and the default region.
The local `.env` file is ignored by Git because it may contain credentials.
`GENERATE_AND_PUBLISH_DB_PASSWORD` controls database password generation and
publishing, and `RETRIEVE_AND_PUBLISH_TLS_CERTIFICATE_BUNDLE` controls the TLS
bundle sequence. Both default to `false` if omitted; only `true` and `false`
are accepted, case-insensitively. `CERTBOT_DRY_RUN` also accepts only `true` or
`false` and defaults to `false`. Set `CERTBOT_EMAIL` and `CERTBOT_DOMAIN` for
the certificate request. Replace the example contact address and domain with
your own values. The tool prints a hint for each disabled sequence explaining
which setting to change in `secrets/.env`.

```sh
cp secrets/.env.example secrets/.env
# Add AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY, and AWS_DEFAULT_REGION to secrets/.env
# Set CERTBOT_EMAIL and CERTBOT_DOMAIN to the values for your certificate

docker run --rm \
  --env-file secrets/.env \
  eduway-secrets
```

When database password generation is enabled, the tool checks that the AWS
variables are present, verifies the AWS identity with STS, then generates and
stores the password. It does not print the password by default. When TLS
retrieval is enabled, the tool runs Certbot non-interactively with the Route 53
DNS plugin. `CERTBOT_DRY_RUN=true` adds Certbot's `--dry-run` option, which
tests against the staging service and does not save certificate files or
publish a secret. Set it to `false` to obtain a production certificate,
Base64-encode the PEM files, and publish them to Secrets Manager. With
`docker run --rm` and no mounted certificate volume, certificate files are
removed when the container exits.

The AWS identity needs permission to call:

- `sts:GetCallerIdentity`
- `secretsmanager:CreateSecret`
- `secretsmanager:PutSecretValue`
- `secretsmanager:TagResource`

For TLS retrieval, it also needs Route 53 permissions for the relevant hosted
zone: `route53:ListHostedZones`, `route53:GetChange`, and
`route53:ChangeResourceRecordSets`. Restrict record changes to the hosted zone
that serves the requested domain.

## TLS certificate bundle secret

When TLS retrieval is enabled and `CERTBOT_DRY_RUN=false`, the tool stores the
Base64-encoded `fullchain.pem` and `privkey.pem` contents as JSON in the
`eduway2026_tls_certificate_bundle` secret's `SecretString`:

```json
{"fullchain":"<base64 fullchain.pem>","privkey":"<base64 privkey.pem>"}
```

The secret is tagged with `Project=EduWay2026`,
`Purpose=TLS Certificate Bundle`, `Environment=Shared`,
`ManagedBy=EduWaySecretsTool`, and `FQDN` set to `CERTBOT_DOMAIN`. On subsequent
runs, the secret value and tags are updated. Base64 is an encoding, not
encryption; Secrets Manager encrypts secret values at rest.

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

To permanently delete the TLS certificate bundle secret immediately, run:

```sh
aws secretsmanager delete-secret \
  --secret-id eduway2026_tls_certificate_bundle \
  --force-delete-without-recovery
```

This command also permanently deletes the TLS bundle secret and all its
versions without a recovery window. Use it only when you intend to remove them.

## Password printing

Password printing is disabled by default in `py/manage_secrets.py`. The
`print_db_password` setting can be temporarily changed to `True` for local
verification. Keep it `False` for normal use, and do not share or commit
printed passwords.
