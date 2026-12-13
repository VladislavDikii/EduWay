import base64
import json
import os
from pathlib import Path
import secrets
import subprocess
import string

import boto3
from botocore.exceptions import BotoCoreError, ClientError


def read_bool_setting(name):
    value = os.environ.get(name, "false").strip().lower()
    if value not in {"true", "false"}:
        raise SystemExit(f"{name} must be either 'true' or 'false'.")
    return value == "true"


def verify_aws_identity():
    required_variables = (
        "AWS_ACCESS_KEY_ID",
        "AWS_SECRET_ACCESS_KEY",
        "AWS_DEFAULT_REGION",
    )
    missing = [name for name in required_variables if not os.environ.get(name)]
    if missing:
        raise SystemExit(
            "Required AWS environment variables are missing: "
            + ", ".join(missing)
        )

    try:
        identity = boto3.client("sts").get_caller_identity()
    except (BotoCoreError, ClientError) as error:
        raise SystemExit(f"AWS credential verification failed: {error}")

    print(f"AWS_DEFAULT_REGION: {os.environ['AWS_DEFAULT_REGION']}")
    print(f"AWS account: {identity['Account']}")
    print(f"AWS caller ARN: {identity['Arn']}")


generate_and_publish_db_password = read_bool_setting(
    "GENERATE_AND_PUBLISH_DB_PASSWORD"
)
retrieve_and_publish_tls_bundle = read_bool_setting(
    "RETRIEVE_AND_PUBLISH_TLS_CERTIFICATE_BUNDLE"
)
certbot_dry_run = read_bool_setting("CERTBOT_DRY_RUN")

if generate_and_publish_db_password or retrieve_and_publish_tls_bundle:
    verify_aws_identity()

if generate_and_publish_db_password:
    alphabet = string.ascii_letters + string.digits + string.punctuation
    password = "".join(secrets.choice(alphabet) for _ in range(32))
    encoded_password = base64.b64encode(password.encode("utf-8")).decode("ascii")
    print_db_password = False  # Set to True temporarily to print the generated password.

    if print_db_password:
        print(f"Generated password: {password}")

    secret_name = "eduway2026_db_password"
    tags = [
        {"Key": "Project", "Value": "EduWay2026"},
        {"Key": "Purpose", "Value": "DatabaseCredentials"},
        {"Key": "Environment", "Value": "Shared"},
        {"Key": "ManagedBy", "Value": "EduWaySecretsTool"},
        {"Key": "Name", "Value": secret_name},
    ]

    secrets_manager = boto3.client("secretsmanager")

    try:
        try:
            secrets_manager.create_secret(
                Name=secret_name,
                Description="EduWay PostgreSQL database password",
                SecretString=encoded_password,
                Tags=tags,
            )
            action = "created"
        except ClientError as error:
            if error.response["Error"]["Code"] != "ResourceExistsException":
                raise

            secrets_manager.put_secret_value(
                SecretId=secret_name,
                SecretString=encoded_password,
            )
            action = "updated"
    except (BotoCoreError, ClientError) as error:
        raise SystemExit(f"Failed to store the database password: {error}")

    print(f"Secret {secret_name} {action} successfully.")
else:
    print(
        "Database password generation and publishing are disabled. "
        "Set GENERATE_AND_PUBLISH_DB_PASSWORD=true in secrets/.env to enable."
    )

if retrieve_and_publish_tls_bundle:
    certbot_email = os.environ.get("CERTBOT_EMAIL", "").strip()
    certbot_domain = os.environ.get("CERTBOT_DOMAIN", "").strip()

    if not certbot_email:
        raise SystemExit("CERTBOT_EMAIL must be set when TLS retrieval is enabled.")
    if not certbot_domain:
        raise SystemExit("CERTBOT_DOMAIN must be set when TLS retrieval is enabled.")

    certbot_command = [
        "certbot",
        "certonly",
        "--non-interactive",
        "--agree-tos",
        "--email",
        certbot_email,
        "--dns-route53",
        "--cert-name",
        certbot_domain,
        "-d",
        certbot_domain,
    ]
    if certbot_dry_run:
        certbot_command.append("--dry-run")

    try:
        subprocess.run(certbot_command, check=True)
    except FileNotFoundError:
        raise SystemExit("Certbot is not installed in the container.")
    except subprocess.CalledProcessError as error:
        raise SystemExit(f"Certbot failed with exit code {error.returncode}.")

    if certbot_dry_run:
        print("Certbot dry run succeeded; certificate bundle publishing skipped.")
    else:
        certificate_directory = Path("/etc/letsencrypt/live") / certbot_domain
        fullchain_path = certificate_directory / "fullchain.pem"
        private_key_path = certificate_directory / "privkey.pem"

        try:
            fullchain_bytes = fullchain_path.read_bytes()
            private_key_bytes = private_key_path.read_bytes()
        except OSError as error:
            raise SystemExit(f"Failed to read the Certbot certificate files: {error}")
        if not fullchain_bytes or not private_key_bytes:
            raise SystemExit("Certbot produced an empty certificate or private key file.")

        encoded_bundle = {
            "fullchain": base64.b64encode(fullchain_bytes).decode("ascii"),
            "privkey": base64.b64encode(private_key_bytes).decode("ascii"),
        }

        secret_name = "eduway2026_tls_certificate_bundle"
        secret_tags = [
            {"Key": "Project", "Value": "EduWay2026"},
            {"Key": "Purpose", "Value": "TLS Certificate Bundle"},
            {"Key": "Environment", "Value": "Shared"},
            {"Key": "ManagedBy", "Value": "EduWaySecretsTool"},
            {"Key": "FQDN", "Value": certbot_domain},
        ]
        secrets_manager = boto3.client("secretsmanager")
        secret_string = json.dumps(encoded_bundle)

        try:
            try:
                secrets_manager.create_secret(
                    Name=secret_name,
                    Description=f"EduWay TLS certificate bundle for {certbot_domain}",
                    SecretString=secret_string,
                    Tags=secret_tags,
                )
                action = "created"
            except ClientError as error:
                if error.response["Error"]["Code"] != "ResourceExistsException":
                    raise

                secrets_manager.put_secret_value(
                    SecretId=secret_name,
                    SecretString=secret_string,
                )
                secrets_manager.tag_resource(
                    SecretId=secret_name,
                    Tags=secret_tags,
                )
                action = "updated"
        except (BotoCoreError, ClientError) as error:
            raise SystemExit(f"Failed to store the TLS certificate bundle: {error}")

        print(f"Secret {secret_name} {action} successfully.")
else:
    print(
        "TLS bundle retrieval and publishing are disabled. "
        "Set RETRIEVE_AND_PUBLISH_TLS_CERTIFICATE_BUNDLE=true in secrets/.env "
        "to enable."
    )
