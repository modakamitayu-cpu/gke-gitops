FROM python:3.13-slim-bookworm

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PIP_NO_CACHE_DIR=1

WORKDIR /app

# Apply operating system security patches
RUN apt-get update \
    && apt-get upgrade -y \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# Remove unnecessary Python build and packaging tools
RUN python -m pip uninstall -y setuptools wheel packaging \
    && python -m pip uninstall -y pip

# Create non-root application user
RUN groupadd --gid 10001 appgroup \
    && useradd \
       --uid 10001 \
       --gid 10001 \
       --no-create-home \
       --shell /usr/sbin/nologin \
       appuser

# Copy application source code
COPY --chown=10001:10001 server.py /app/server.py

# Run as non-root user
USER 10001:10001

EXPOSE 8080

CMD ["python", "/app/server.py"]