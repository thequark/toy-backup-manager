#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

echo "==> Building and starting local Postgres sandbox..."
docker compose up -d --build

echo "==> Waiting for Postgres to become ready..."
for _ in $(seq 1 30); do
  if docker compose exec -T -u postgres postgres pg_isready -U postgres -d production_db >/dev/null 2>&1; then
    break
  fi
  sleep 1
done

echo "==> Initializing pgbench dataset (scale factor 1 = 100,000 accounts)..."
docker compose exec -T -u postgres postgres pgbench -i -s 1 -q production_db

echo "==> Initial table row counts:"
docker compose exec -T -u postgres postgres psql -U postgres -d production_db -f /sql/inspect_tables.sql
