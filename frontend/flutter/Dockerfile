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
