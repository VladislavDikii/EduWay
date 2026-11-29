# EduWay frontend

## Frontend design

The frontend is a Flutter app for account access, subject and topic browsing,
quizzes, and ticket history. It communicates with the backend through its REST
API.

## Containerization

The Dockerfile builds the Flutter app for the web, then serves the generated
static files with Nginx in an Alpine-based image.

Build the image from the repository root:

```sh
docker build -f frontend/flutter/Dockerfile -t eduway-frontend:1.0.0 frontend/flutter
```

Run it locally on port 8080:

```sh
docker run --rm -p 8080:80 eduway-frontend:1.0.0
```

### Container build status

- Flutter SDK `3.27.0`: Docker image build succeeded.
- Flutter SDK `3.50.0`: not tried yet.
