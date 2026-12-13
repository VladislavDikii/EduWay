FROM alpine:20260805

RUN apk add --no-cache python3 py3-boto3 certbot certbot-dns-route53

WORKDIR /app

COPY py/manage_secrets.py .

CMD ["python3", "manage_secrets.py"]
