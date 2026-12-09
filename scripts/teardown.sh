#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

# Removes container, private network, named volumes (pgdata + backups), and local image
docker compose down -v --rmi local --remove-orphans
