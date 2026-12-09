#!/usr/bin/env bash
# ==============================================================================
# Logical Deletion & Point-in-Time Recovery (PITR)
# Usage: ./demos/02_pitr_restore.sh [--step]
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

echo "=== Logical Deletion & Point-in-Time Recovery (PITR) ==="

echo -e "\n==> Ensuring a fresh 'baseline' backup exists:"
if ! bkp list | grep -q '^baseline '; then
  bkp backup baseline
fi
bkp list
pause

echo -e "\n==> Running 250 post-backup transactions via pgbench:"
docker compose exec -T -u postgres postgres pgbench -t 250 production_db | grep -E 'processed|tps'
inspect

TARGET_TIME="$(docker compose exec -T -u postgres postgres \
  psql -U postgres -d production_db -Atc "SELECT to_char(clock_timestamp() AT TIME ZONE 'UTC', 'YYYY-MM-DD HH24:MI:SS.US+00');")"
echo "Captured safe recovery target timestamp: ${TARGET_TIME}"
sleep 1
pause

echo -e "\n==> Simulating accidental unconstrained DELETE on pgbench_accounts:"
docker compose exec -T -u postgres postgres \
  psql -U postgres -d production_db -c "DELETE FROM pgbench_accounts;"
inspect
pause

echo -e "\n==> Switching WAL so recent transactions are archived:"
docker compose exec -T -u postgres postgres \
  psql -U postgres -d production_db -c "SELECT pg_switch_wal();" >/dev/null
sleep 2
pause

echo -e "\n==> Executing PITR restore to '${TARGET_TIME}':"
bkp_restore baseline --target-time "${TARGET_TIME}"
pause

echo -e "\n==> Verifying recovered table counts (100,000 accounts AND 250 history rows):"
inspect
echo "=== PITR Demo Complete ==="
