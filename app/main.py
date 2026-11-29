import os

from fastapi import FastAPI

app = FastAPI(title="devops-pipeline")

# Version injected at Docker build time (commit sha); "dev" locally.
APP_VERSION = os.getenv("APP_VERSION", "dev")


@app.get("/health")
def health():
    return {"status": "ok"}


@app.get("/version")
def version():
    return {"version": APP_VERSION}
