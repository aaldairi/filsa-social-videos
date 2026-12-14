# filsa-backup-runner: one-shot job image (no server, no volume, no public domain).
FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl gnupg lsb-release \
 && install -d /usr/share/postgresql-common/pgdg \
 && curl -fsS https://www.postgresql.org/media/keys/ACCC4CF8.asc -o /usr/share/postgresql-common/pgdg/apt.postgresql.org.asc \
 && echo "deb [signed-by=/usr/share/postgresql-common/pgdg/apt.postgresql.org.asc] https://apt.postgresql.org/pub/repos/apt bookworm-pgdg main" > /etc/apt/sources.list.d/pgdg.list \
 && apt-get update && apt-get install -y --no-install-recommends postgresql-client-17 age awscli jq openssl \
 && rm -rf /var/lib/apt/lists/* && useradd -r -m -u 10001 runner
COPY --chown=root:root entrypoint.sh backup_run.sh probe.sql fingerprint.sql pg17_root_ca.crt /app/
RUN chmod 0555 /app/*.sh
USER runner
WORKDIR /tmp
ENTRYPOINT ["/app/entrypoint.sh"]
