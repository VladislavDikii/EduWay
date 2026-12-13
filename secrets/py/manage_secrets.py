import base64
import os
import secrets
import string

import boto3
from botocore.exceptions import BotoCoreError, ClientError


required_variables = (
    "AWS_ACCESS_KEY_ID",
    "AWS_SECRET_ACCESS_KEY",
    "AWS_DEFAULT_REGION",
)

all_present = True

for name in required_variables:
    present = bool(os.environ.get(name))
    print(f"{name}: {'present' if present else 'missing'}")
    all_present = all_present and present

if not all_present:
    raise SystemExit("Required environment variables are missing.")

try:
    identity = boto3.client("sts").get_caller_identity()
except (BotoCoreError, ClientError) as error:
    raise SystemExit(f"AWS credential verification failed: {error}")

print(f"AWS_DEFAULT_REGION: {os.environ['AWS_DEFAULT_REGION']}")
print(f"AWS account: {identity['Account']}")
print(f"AWS caller ARN: {identity['Arn']}")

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
