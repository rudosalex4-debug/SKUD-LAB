#!/bin/sh
set -eu
test "$(hostname -s)" = pve-01
test -c /dev/kvm
cd /var/lib/vz/import
content=$(pvesh get /storage/local --output-format json | python3 -c 'import json,sys; print(json.load(sys.stdin)["content"])')
case ",$content," in
    *,import,*) ;;
    *) pvesm set local --content "$content,import" ;;
esac
if [ ! -s skud-opnsense.qcow2 ]; then
    python3 - <<'PY'
import bz2
import shutil
with bz2.open('skud-opnsense.img.bz2') as source, open('skud-opnsense.img', 'wb') as target:
    shutil.copyfileobj(source, target)
PY
    qemu-img convert -f raw -O qcow2 skud-opnsense.img skud-opnsense.tmp
    mv skud-opnsense.tmp skud-opnsense.qcow2
    rm skud-opnsense.img
fi
if [ ! -s skud-debian.qcow2 ]; then
    mv skud-debian.part skud-debian.qcow2
fi
rm -f skud-opnsense.img.bz2 skud-debian.part
