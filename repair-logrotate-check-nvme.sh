#!/bin/bash
set -Eeuo pipefail
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
umask 077
[[ $EUID -eq 0 ]] || { echo 'Run with sudo.' >&2; exit 1; }
legacy=/etc/logrotate.d/cloud-init
retained=/etc/logrotate.d/cloud-init-base
[[ -f $retained ]]
backup=$(mktemp -d /var/backups/logrotate-repair.XXXXXXXX)
echo "Backup and diagnostic reports: $backup"
if [[ -f $legacy ]]; then
    cmp -s "$legacy" "$retained" || {
        echo 'Cloud-init rules differ; stopping for review.' >&2; exit 1;
    }
    cp -a "$retained" "$backup/cloud-init-base.original"
    mv "$legacy" "$backup/cloud-init.original"
    if ! logrotate --debug /etc/logrotate.conf > "$backup/logrotate-debug.txt" 2>&1; then
        mv "$backup/cloud-init.original" "$legacy"
        cat "$backup/logrotate-debug.txt"
        echo 'Validation failed; original rule restored.' >&2
        exit 1
    fi
else
    logrotate --debug /etc/logrotate.conf > "$backup/logrotate-debug.txt" 2>&1
fi
echo 'Logrotate validation passed. No logs rotated.'
if ! command -v smartctl >/dev/null; then
    apt-get --no-remove install smartmontools
fi
set +e
smartctl -x /dev/nvme0n1 2>&1 | tee "$backup/nvme-smart.txt"
smart_result=${PIPESTATUS[0]}
set -e
echo "smartctl exit status: $smart_result"
echo "Reports preserved in $backup. No reboot or SMART self-test performed."
