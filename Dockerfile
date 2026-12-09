FROM postgres:19

COPY bin/toy-backup-manager /usr/local/bin/toy-backup-manager
COPY sql/inspect_tables.sql /sql/inspect_tables.sql

RUN chmod 0755 /usr/local/bin/toy-backup-manager \
    && chmod 0644 /sql/inspect_tables.sql \
    && mkdir -p /backups/wal_archive \
    && chown -R postgres:postgres /backups
