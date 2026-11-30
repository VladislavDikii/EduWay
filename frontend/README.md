# EduWay frontend

## Frontend design

The frontend is a Flutter app for account access, subject and topic browsing,
quizzes, and ticket history. It communicates with the backend through its REST
API.

## Containerization

### Current implementation: build-time API URL configuration

The Dockerfile builds the Flutter app for the web, then serves the generated
static files with Nginx in an Alpine-based image.

Build the image from the repository root:

```sh
docker build -f frontend/flutter/Dockerfile -t eduway-frontend:1.0.0 frontend/flutter
```

The default API URL is `http://127.0.0.1:8000`, intended for local browser
development. To build an image for another environment, pass its backend URL:

```sh
docker build \
  --build-arg API_BASE_URL=https://api.example.com \
  -f frontend/flutter/Dockerfile \
  -t eduway-frontend:1.0.0 \
  frontend/flutter
```

The URL is compiled into the Flutter web app, so changing it requires rebuilding
the image. Use an HTTPS backend URL when serving the frontend over HTTPS.

Run it locally on port 8080:

```sh
docker run --rm -p 8080:80 eduway-frontend:1.0.0
```

#### Container build status

- Flutter SDK `3.27.0`: Docker image build succeeded.
- Flutter SDK `3.50.0`: not tried yet.

### Possible alternative: runtime API URL configuration

The goal is to build one frontend image and set its backend URL when the
container starts.

Implementation outline:

1. Add `docker/config.js.template` containing a JavaScript config object with
   an `apiBaseUrl` placeholder.
2. Load `/config.js` from `web/index.html` before `flutter_bootstrap.js`.
3. Add shared Flutter configuration that reads the JavaScript object for web
   builds. Keep a `--dart-define` fallback for native builds, since native
   Flutter apps cannot read a browser JavaScript global.
4. Add `docker/entrypoint.sh`. At container startup, it should JSON-encode
   `API_BASE_URL`, generate `/var/lib/nginx/html/config.js` from the template,
   and then start Nginx.
5. Update the Dockerfile to install `jq`, copy the template and entrypoint
   script into the image, and use the script as the container entrypoint.
   Remove the build-time `API_BASE_URL` argument and `--dart-define` from the
   web build.

<details>
<summary>Example Dockerfile</summary>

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
<summary>Example <code>entrypoint.sh</code></summary>

```sh
#!/bin/sh
set -eu

: "${API_BASE_URL:=http://127.0.0.1:8000}"

API_BASE_URL_JSON=$(jq -Rn --arg url "$API_BASE_URL" '$url')
export API_BASE_URL_JSON

awk '
  {
    marker = "__API_BASE_URL_JSON__"
    position = index($0, marker)

    if (position) {
      printf "%s%s%s\n",
        substr($0, 1, position - 1),
        ENVIRON["API_BASE_URL_JSON"],
        substr($0, position + length(marker))
    } else {
      print
    }
  }
' /etc/eduway/config.js.template \
  > /var/lib/nginx/html/config.js

exec nginx -g 'daemon off;'
```

</details>

<details>
<summary>Example <code>config.js.template</code></summary>

```js
window.EDUWAY_CONFIG = Object.freeze({
  apiBaseUrl: __API_BASE_URL_JSON__
});
```

</details>

After implementation, build the image without specifying the backend URL:

```sh
docker build \
  -f frontend/flutter/Dockerfile \
  -t eduway-frontend:1.0.0 \
  frontend/flutter
```

Set the URL when starting the container:

```sh
docker run --rm -p 8080:80 \
  -e API_BASE_URL=https://api.example.com \
  eduway-frontend:1.0.0
```

The API URL is public client configuration and must not contain secrets. Use an
HTTPS backend URL when serving the frontend over HTTPS.
