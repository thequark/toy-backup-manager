FROM postgres:19

COPY bin/toy-backup-manager /usr/local/bin/toy-backup-manager
COPY sql/inspect_tables.sql /sql/inspect_tables.sql

RUN chmod +x /usr/local/bin/toy-backup-manager \
    && mkdir -p /backups/wal_archive \
    && chown -R postgres:postgres /backups
