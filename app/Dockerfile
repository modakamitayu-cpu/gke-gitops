FROM python:3.13-slim-bookworm

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1

WORKDIR /app

# Apply available operating system security patches
RUN apt-get update \
    && apt-get upgrade -y \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# Update Python packaging tools
RUN python -m pip install --no-cache-dir --upgrade \
    pip setuptools wheel

# Create a non-root application user
RUN groupadd --gid 10001 appgroup \
    && useradd \
       --uid 10001 \
       --gid 10001 \
       --no-create-home \
       --shell /usr/sbin/nologin \
       appuser

# Copy application source code
COPY --chown=10001:10001 server.py /app/server.py

# Run the application as a non-root user
USER 10001:10001

EXPOSE 8080

CMD ["python", "/app/server.py"]