#!/usr/bin/env bash
# ==============================================================================
# Physical Data Directory Deletion & Restore
# Usage: ./demos/01_physical_restore.sh [--step]
# ==============================================================================
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${REPO_ROOT}"

STEP_MODE=0
[[ "${1:-}" == "--step" ]] && STEP_MODE=1

pause() {
  if [[ "${STEP_MODE}" -eq 1 ]]; then
    read -r -p "Press [Enter] to continue..."
  fi
}

inspect() {
  docker compose exec -T -u postgres postgres psql -U postgres -d production_db -f /sql/inspect_tables.sql
}

echo "=== Physical Data Directory Deletion & Restore ==="

echo -e "\n Inspecting baseline table counts:"
inspect
pause

echo -e "\n Creating physical backup 'baseline':"
./bin/toy-backup-manager backup baseline
./bin/toy-backup-manager list
pause

echo -e "\n Simulating storage volume loss (wiping PGDATA while stopped):"
docker compose stop postgres >/dev/null
docker compose run --rm --no-deps --user postgres --entrypoint bash postgres \
  -c 'find /var/lib/postgresql/data -mindepth 1 -delete && ls -la /var/lib/postgresql/data'
pause

echo -e "\n Restoring backup 'baseline' and restarting Postgres:"
./bin/toy-backup-manager restore baseline
pause

echo -e "\n Verifying restored table counts:"
inspect
echo "=== Complete ==="
