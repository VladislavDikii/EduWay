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

Build the image from the repository root without setting the API URL:

```sh
docker build \
  -f frontend/flutter/Dockerfile \
  -t eduway-frontend:1.0.0 \
  frontend/flutter
```

Set the API URL when starting the container. For local direct requests to the
backend:

```sh
docker run --rm -p 8080:80 \
  -e API_BASE_URL=http://127.0.0.1:8000 \
  eduway-frontend:1.0.0
```

The local `compose.yaml` sets this environment variable for the frontend
service. Start the whole stack from the repository root with:

```sh
docker compose up --build
```

For remote deployment, set `API_BASE_URL` to the public backend URL when the
browser calls the backend directly. If Nginx proxies `/api/` requests to the
backend on the same origin, set it to the frontend's public origin instead,
such as `https://eduway.example.com`. Use HTTPS when the frontend is served
over HTTPS. The API URL is public client configuration and must not contain
secrets.

Native Flutter builds do not use the JavaScript configuration file. They keep
the compile-time `API_BASE_URL` fallback, which can be set with
`--dart-define=API_BASE_URL=...` when building a native app.

The frontend Dockerfile, Nginx configuration, runtime config template, and
entrypoint script are shown below for reference.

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
<summary>Nginx configuration</summary>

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
