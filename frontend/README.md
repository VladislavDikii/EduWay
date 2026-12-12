# EduWay frontend

## Frontend design

The frontend is a Flutter client with web and native app targets. It provides
account access, subject and topic browsing, quiz sessions, user profiles, and
ticket history.

- `main.dart` provides the registration and login screens.
- `home_screen.dart` provides the main app navigation.
- `page/` contains the home, topics, and profile screens, plus dialogs for
  ticket setup and username changes.
- `test_screen.dart` manages quiz sessions, including drawing tickets,
  checking answers, submitting responses, and displaying results.
- `ticket_history_screen.dart` displays past tickets and lets the user clear
  their history.
- `services/api_service.dart` handles subject, topic, question, and ticket API
  requests. `services/auth_service.dart` handles account operations.
- `config.dart` supplies the API URL: the web app reads it from the runtime
  JavaScript configuration, while native builds use the `API_BASE_URL`
  compile-time value.

Authentication is an MVP: the client keeps the current username in memory and
sends it with user-specific requests. It does not persist a login session or
token.

## Containerization

### Current implementation: runtime API URL configuration

The Dockerfile builds the Flutter web app once and serves its static files with
Nginx in an Alpine-based image. At container startup, an entrypoint script uses
the `API_BASE_URL` environment variable to generate a JavaScript configuration
file. The browser loads this file before Flutter starts, so the same image can
be used with different API URLs. `web/config.js` provides the local development
default; the container entrypoint replaces it in the served web root at
startup. Nginx serves the generated file without caching it.

#### Building the image

Build the image from the repository root without setting the API URL:

```sh
docker build \
  --platform linux/amd64 \
  -f frontend/flutter/Dockerfile \
  -t eduway-frontend:1.0.0 \
  frontend/flutter
```

#### Authenticate to ECR and push

The frontend ECR repository is created by the Terraform module at
`terraform/aws/modules/ecr/`. See its
[README](../terraform/aws/modules/ecr/README.md) for provisioning instructions.
Configure AWS credentials as described in the
[backend README](../backend/README.md#configure-aws-credentials), and use an
identity that can authenticate to ECR and push images.

After creating the repository and building `eduway-frontend:1.0.0`, run these
commands from the repository root:

```sh
AWS_REGION="${AWS_DEFAULT_REGION:-eu-central-1}"
ECR_REPOSITORY=eduway2026frontend
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
ECR_REGISTRY="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"

aws ecr get-login-password --region "$AWS_REGION" \
  | docker login --username AWS --password-stdin "$ECR_REGISTRY"

docker tag eduway-frontend:1.0.0 \
  "${ECR_REGISTRY}/${ECR_REPOSITORY}:1.0.0"

docker push "${ECR_REGISTRY}/${ECR_REPOSITORY}:1.0.0"
```

The repository name must match the one configured in `terraform.tfvars`.
Replace `1.0.0` with the image version you are publishing.

#### EC2 deployment

The EC2 Compose configuration pulls `eduway2026frontend:1.0.0` from ECR and
sets its API base URL to `http://<APP_NAME>.<DOMAIN_NAME>`. The frontend's
Nginx proxy forwards API and documentation requests to the backend service on
the Compose network. Publish the image with the expected tag before running
the manual **Deploy EduWay AWS Infrastructure** workflow. The current EC2
deployment serves HTTP only; HTTPS/TLS termination is not configured yet. See
the [AWS Terraform guide](../terraform/aws/README.md#github-actions-deployment-and-teardown)
for the workflow inputs and deployment order.

#### Local Compose API routing options

Run these commands from the repository root. The default local setup sends API
requests directly from the browser to the backend:

```sh
docker compose -f compose.yaml up --build -d
```

Open the frontend at `http://127.0.0.1:8080`. The browser sends API requests
to `http://127.0.0.1:8000`.

To route API requests through the frontend's Nginx server instead, start the
stack with the local proxy override:

```sh
docker compose -f compose.yaml -f compose.proxy.yaml up --build -d
```

In this mode, the browser sends requests to `http://127.0.0.1:8080`, and Nginx
forwards `/api/`, `/docs`, `/redoc`, and `/openapi.json` to the `backend`
service over the Compose network. See the [proxy.conf](flutter/nginx/proxy.conf)
file. The base `compose.yaml` still publishes backend port `8000`, so the
backend remains directly reachable from the host in proxy mode as well.

These Compose options are for local deployments. In a remote deployment, keep
the backend behind Nginx and proxy API requests on the frontend's origin. Set
`API_BASE_URL` to the frontend's public origin, and use a remote-specific Nginx
configuration to forward those requests to the backend.

#### Configuration examples

The frontend Dockerfile, Nginx configuration, runtime config template, and
entrypoint script examples are shown below for reference.

<details>
<summary>Dockerfile</summary>

```dockerfile
FROM ghcr.io/cirruslabs/flutter:3.27.0 AS build

WORKDIR /app
COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get

COPY . .
RUN flutter build web --release --base-href /

FROM alpine:20260805

RUN apk add --no-cache nginx jq \
    && mkdir -p /run/nginx /etc/eduway \
    && rm -f /etc/nginx/http.d/default.conf

COPY --from=build /app/build/web/ /var/lib/nginx/html/
COPY nginx/frontend.conf /etc/nginx/http.d/frontend.conf
COPY docker/config.js.template /etc/eduway/config.js.template
COPY docker/entrypoint.sh /usr/local/bin/eduway-entrypoint

RUN chmod +x /usr/local/bin/eduway-entrypoint

ENV API_BASE_URL=http://127.0.0.1:8000

EXPOSE 80

ENTRYPOINT ["/usr/local/bin/eduway-entrypoint"]
```

</details>

<details>
<summary>Default Nginx configuration (<code>frontend.conf</code>, direct API mode)</summary>

```nginx
server {
    listen 80 default_server;
    listen [::]:80 default_server;

    root /var/lib/nginx/html;

    location = /config.js {
        add_header Cache-Control "no-store";
    }

    location / {
        index index.html;
        try_files $uri $uri/ /index.html;
    }
}
```

</details>

<details>
<summary><code>entrypoint.sh</code></summary>

```sh
#!/bin/sh
set -eu

: "${API_BASE_URL:=http://127.0.0.1:8000}"

API_BASE_URL_JSON=$(jq -Rn --arg url "$API_BASE_URL" '$url')
export API_BASE_URL_JSON

config_file=/var/lib/nginx/html/config.js
temporary_file="${config_file}.tmp"

awk '
  {
    marker = "__API_BASE_URL_JSON__"
    position = index($0, marker)

    if (position) {
      printf "%s%s%s\n",
        substr($0, 1, position - 1),
        ENVIRON["API_BASE_URL_JSON"],
        substr($0, position + length(marker))
      replacements++
    } else {
      print
    }
  }
  END {
    if (replacements != 1) {
      print "expected exactly one API URL placeholder in config template" > "/dev/stderr"
      exit 1
    }
  }
' /etc/eduway/config.js.template > "$temporary_file"

mv "$temporary_file" "$config_file"
exec nginx -g 'daemon off;'
```

</details>

<details>
<summary><code>config.js.template</code></summary>

```js
window.EDUWAY_CONFIG = Object.freeze({
  apiBaseUrl: __API_BASE_URL_JSON__
});
```

</details>

#### Container build status

- Flutter SDK `3.27.0`: Docker image build succeeded.
- Flutter SDK `3.50.0`: not tried yet.
