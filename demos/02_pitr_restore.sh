#!/usr/bin/env bash
# ==============================================================================
# Logical Deletion & Point-in-Time Recovery (PITR)
# Usage: ./demos/02_pitr_restore.sh [--step]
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

echo "=== Logical Deletion & Point-in-Time Recovery (PITR) ==="

echo -e "\n Ensuring a fresh 'baseline' backup exists:"
if [[ ! -d backups/baseline ]]; then
  ./bin/toy-backup-manager backup baseline
fi
./bin/toy-backup-manager list
pause

echo -e "\n Running post-backup transactions via pgbench:"
docker compose exec -T -u postgres postgres pgbench -t 250 -q production_db
inspect

echo -e "\n Capture exact UTC timestamp from Postgres right before the mistake"
TARGET_TIME="$(docker compose exec -T -u postgres postgres \
  psql -U postgres -d production_db -Atc "SELECT to_char(clock_timestamp() AT TIME ZONE 'UTC', 'YYYY-MM-DD HH24:MI:SS.US+00');")"
echo "Captured safe recovery target timestamp: ${TARGET_TIME}"
sleep 1
pause

echo -e "\nSimulating accidental unconstrained DELETE on pgbench_accounts:"
docker compose exec -T -u postgres postgres \
  psql -U postgres -d production_db -c "DELETE FROM pgbench_accounts WHERE 1=1;"
inspect
pause

echo -e "\nSwitching WAL so recent transactions are archived:"
docker compose exec -T -u postgres postgres \
  psql -U postgres -d production_db -c "SELECT pg_switch_wal();" >/dev/null
sleep 2
pause

echo -e "\nExecuting PITR restore to '${TARGET_TIME}':"
./bin/toy-backup-manager restore baseline --target-time "${TARGET_TIME}"
pause

echo -e "\nVerifying recovered table counts:"
inspect
echo "=== Complete ==="
