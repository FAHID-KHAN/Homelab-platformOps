#!/bin/bash
set -Eeuo pipefail
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
umask 077
[[ $EUID -eq 0 ]] || { echo 'Run with sudo.' >&2; exit 1; }
systemctl is-active --quiet postgresql@16-main.service || {
    echo 'PostgreSQL 16 is not running; stopping for review.' >&2; exit 1;
}
for version in 12 14; do
    [[ -f /etc/postgresql/$version/main/start.conf ]]
done
backup=$(mktemp -d /var/backups/postgresql-startup.XXXXXXXX)
echo "Startup configuration backups: $backup"
for version in 12 14; do
    config=/etc/postgresql/$version/main/start.conf
    cp -a "$config" "$backup/$version-main.start.conf"
    printf '# Manual startup only; original configuration backed up in %s\nmanual\n' "$backup" > "$config"
done
systemctl daemon-reload
systemctl stop postgresql@12-main.service postgresql@14-main.service
for version in 12 14; do
    if systemctl is-active --quiet postgresql@$version-main.service; then
        echo "PostgreSQL $version is still running; review required." >&2
        exit 1
    fi
done
systemctl is-active --quiet postgresql@16-main.service
pg_lsclusters
echo 'PostgreSQL 12 and 14 stopped and set to manual startup. PostgreSQL 16 remains running.'
echo 'Database files and packages retained. PostgreSQL 16 port remains unchanged (5434).'
