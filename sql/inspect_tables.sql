SELECT 'pgbench_branches' AS table_name, COUNT(*) AS row_count FROM pgbench_branches
UNION ALL
SELECT 'pgbench_tellers',  COUNT(*) FROM pgbench_tellers
UNION ALL
SELECT 'pgbench_accounts', COUNT(*) FROM pgbench_accounts
UNION ALL
SELECT 'pgbench_history',  COUNT(*) FROM pgbench_history;
