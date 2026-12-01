FROM python:3.13-slim@sha256:0000000000000000000000000000000000000000000000000000000000000000 AS base
# Replace digest above with pinned upstream python:3.13-slim digest in release pipeline
WORKDIR /app
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PYTHONPATH=/app

RUN groupadd -r -g 10001 nativesbox && useradd -r -u 10001 -g nativesbox nativesbox \
    && pip install --no-cache-dir fastapi uvicorn pydantic

COPY --chown=nativesbox:nativesbox server.py /app/server.py
USER 10001:10001
EXPOSE 8090
CMD ["uvicorn", "server:app", "--host", "0.0.0.0", "--port", "8090"]
