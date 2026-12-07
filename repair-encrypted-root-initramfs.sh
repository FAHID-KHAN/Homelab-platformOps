#!/bin/bash
set -Eeuo pipefail
export PATH=/usr/sbin:/usr/bin:/sbin:/bin
umask 077

[[ $EUID -eq 0 ]] || { echo 'Run this script with sudo.' >&2; exit 1; }
kernel=7.0.0-42-generic
image=/boot/initrd.img-$kernel
expected='nvme0n1p3_crypt UUID=521cf1e5-85c8-4a73-be1f-e7a5360ab713 none luks,discard'
[[ $(uname -r) == "$kernel" && -f $image && ! -L $image ]]
[[ $(findmnt -n -o SOURCE /) == /dev/mapper/vgubuntu-root ]]
[[ $(grep -cvE '^[[:space:]]*(#|$)' /etc/crypttab) == 1 ]]
grep -Fxq "$expected" /etc/crypttab || {
    echo 'crypttab differs from the diagnosed configuration; stopping.' >&2
    exit 1
}
[[ $(df --output=avail -B1 /boot | tail -1) -gt 160000000 ]]
[[ $(df --output=avail -B1 /var/tmp | tail -1) -gt 1500000000 ]]

backup=$(mktemp -d /var/tmp/encrypted-root-repair.XXXXXXXX)
echo "Backups and build evidence: $backup"
cp -a /etc/crypttab "$backup/crypttab.original"
cp -a "$image" "$backup/initrd.original"
sha256sum "$backup/initrd.original" > "$backup/original.sha256"
installed=0
rollback() {
    result=$?
    if [[ $installed == 0 ]]; then
        cp -a "$backup/crypttab.original" /etc/crypttab
        echo "Repair stopped; original crypttab restored. Evidence: $backup" >&2
    else
        echo "Verified image installed. Backups: $backup" >&2
    fi
    exit "$result"
}
trap rollback EXIT
printf '%s,initramfs\n' "$expected" > /etc/crypttab
TMPDIR="$backup" mkinitramfs -o "$backup/initrd.candidate" "$kernel" 2>&1 | tee "$backup/build.log"
unmkinitramfs "$backup/initrd.candidate" "$backup/extracted"
python3 - "$backup/extracted" <<'PY'
import pathlib, sys
files = list(pathlib.Path(sys.argv[1]).rglob('cryptroot/crypttab'))
entries = [line.split() for p in files for line in p.read_text().splitlines()
           if line.strip() and not line.lstrip().startswith('#')]
expected = ['nvme0n1p3_crypt', 'UUID=521cf1e5-85c8-4a73-be1f-e7a5360ab713', 'none']
assert len(entries) == 1, f'Unexpected embedded crypttab entries: {entries}'
assert entries[0][:3] == expected, f'Incorrect root mapping: {entries}'
assert {'luks', 'discard', 'initramfs'} <= set(entries[0][3].split(',')), entries
print('Verified embedded encrypted-root mapping:', ' '.join(entries[0]))
PY
lsinitramfs "$backup/initrd.candidate" > "$backup/inventory.txt"
grep -qx 'usr/sbin/cryptsetup' "$backup/inventory.txt"
grep -qx 'usr/sbin/lvm' "$backup/inventory.txt"
stage=$(mktemp /boot/.encrypted-root-initrd.XXXXXXXX)
install -m 0600 "$backup/initrd.candidate" "$stage"
cmp "$backup/initrd.candidate" "$stage"
sync -f "$stage"
mv -fT "$stage" "$image"
installed=1
sync -f /boot
cmp "$backup/initrd.candidate" "$image"
echo 'Repair complete for 7.0.0-42-generic. No reboot performed.'
echo "Original crypttab and initramfs preserved in $backup"
