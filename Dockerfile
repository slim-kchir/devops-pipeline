# Official slim Python image
FROM python:3.13-slim

# Links the ghcr.io package to this GitHub repository
LABEL org.opencontainers.image.source="https://github.com/slim-kchir/devops-pipeline"

# App version (the CI passes the commit sha: --build-arg APP_VERSION=...)
ARG APP_VERSION=dev

# No .pyc files, logs shown immediately
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    APP_VERSION=${APP_VERSION}

WORKDIR /app

# Dependencies first: Docker caches this layer
# as long as requirements.txt does not change.
COPY requirements.txt .
# pip is only needed to install: remove it afterwards, in the same layer
RUN pip install --no-cache-dir -r requirements.txt \
    && pip uninstall -y pip

# Application code
COPY app/ ./app/

# Do not run as root inside the container
RUN useradd --create-home appuser
USER appuser

EXPOSE 8000

# Docker itself checks that the API responds (curl is not in the slim image)
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health')"

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
