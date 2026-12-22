#!/usr/bin/env bash
# Runs the API locally against the Postgres started by `docker compose up -d db`.
set -euo pipefail

export DATABASE_HOST="${DATABASE_HOST:-127.0.0.1}"
export DATABASE_PORT="${DATABASE_PORT:-5432}"
export DATABASE_NAME="${DATABASE_NAME:-vapor_database}"
export DATABASE_USERNAME="${DATABASE_USERNAME:-vapor_username}"
export DATABASE_PASSWORD="${DATABASE_PASSWORD:-vapor_password}"
export DATABASE_TLS="${DATABASE_TLS:-disable}"
export AUTO_MIGRATE="${AUTO_MIGRATE:-true}"

echo "🚀 Starting the VerhuisVriend API on http://127.0.0.1:8080/api/v1"
swift run App serve --hostname 127.0.0.1 --port 8080
