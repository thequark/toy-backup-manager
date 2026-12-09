#!/usr/bin/env bash
# ==============================================================================
# Physical Data Directory Deletion & Restore
# Usage: ./demos/01_physical_restore.sh [--step]
# ==============================================================================
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

STEP_MODE=0
[[ "${1:-}" == "--step" ]] && STEP_MODE=1

pause() { [[ "${STEP_MODE}" -eq 1 ]] && read -r -p "Press [Enter] to continue..." || true; }

inspect() {
  docker compose exec -T -u postgres postgres psql -U postgres -d production_db -f /sql/inspect_tables.sql
}

bkp() {
  docker compose exec -T -u postgres postgres toy-backup-manager "$@"
}

bkp_restore() {
  docker compose stop postgres >/dev/null 2>&1
  docker compose --progress quiet run --rm --no-deps --user postgres \
    --entrypoint toy-backup-manager postgres restore "$@"
  docker compose start postgres >/dev/null 2>&1

  for _ in $(seq 1 30); do
    in_rec=$(docker compose exec -T -u postgres postgres \
      psql -U postgres -d production_db -Atc "SELECT pg_is_in_recovery();" 2>/dev/null || echo "t")
    [[ "${in_rec}" == "f" ]] && return 0
    sleep 1
  done
  echo "ERROR: Timed out waiting for Postgres recovery." >&2
  exit 1
}

echo "=== Physical Data Directory Deletion & Restore ==="

echo -e "\n==> Inspecting baseline table counts:"
inspect
pause

echo -e "\n==> Creating physical backup 'baseline':"
bkp backup baseline
bkp list
pause

echo -e "\n==> Simulating storage volume loss (wiping PGDATA while stopped):"
docker compose stop postgres >/dev/null 2>&1
docker compose --progress quiet run --rm --no-deps --user postgres --entrypoint bash postgres \
  -c 'find "$PGDATA" -mindepth 1 -delete && ls -la "$PGDATA"'
pause

echo -e "\n==> Restoring backup 'baseline' and restarting Postgres:"
bkp_restore baseline
pause

echo -e "\n==> Verifying restored table counts:"
inspect
echo "=== Physical Restore Demo Complete ==="
