FROM ghcr.io/cirruslabs/flutter:3.27.0 AS build

WORKDIR /app
COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get

COPY . .
ARG API_BASE_URL=http://127.0.0.1:8000
RUN flutter build web --release --base-href / \
    --dart-define=API_BASE_URL=${API_BASE_URL}

FROM alpine:20260805

RUN apk add --no-cache nginx \
    && mkdir -p /run/nginx \
    && rm -f /etc/nginx/http.d/default.conf

COPY --from=build /app/build/web/ /var/lib/nginx/html/
COPY nginx/frontend.conf /etc/nginx/http.d/frontend.conf

EXPOSE 80

CMD ["nginx", "-g", "daemon off;"]
