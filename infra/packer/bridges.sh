#!/bin/sh
set -eu
test "$(hostname -s)" = "pve-01"
pveversion
if [ ! -c /dev/kvm ]; then
    echo "Missing /dev/kvm. Check VT-x/EPT and vhv.enable on PVE-01." >&2
    exit 1
fi

find_nic() {
    for nic in /sys/class/net/*; do
        [ -e "$nic/device" ] || continue
        if [ "$(cat "$nic/address")" = "$1" ]; then
            basename "$nic"
            return 0
        fi
    done
    echo "No physical interface for $1" >&2
    return 1
}

mgmt=$(find_nic "$MGMT_MAC")
wan=$(find_nic "$WAN_MAC")
test "$mgmt" != "$wan"
test -e "/sys/class/net/vmbr0/brif/$mgmt"
ip -4 address show dev vmbr0 | grep -F "inet $MGMT_IP/24 "

cd /etc/network
test ! -e interfaces.new
cp -p interfaces interfaces.before-skud
cat > interfaces.skud <<EOF
auto lo
iface lo inet loopback

iface $mgmt inet manual
iface $wan inet manual

auto vmbr0
iface vmbr0 inet static
    address $MGMT_IP/24
    bridge-ports $mgmt
    bridge-stp off
    bridge-fd 0

auto vmbr1
iface vmbr1 inet manual
    bridge-ports $wan
    bridge-stp off
    bridge-fd 0

auto vmbr2
iface vmbr2 inet manual
    bridge-ports none
    bridge-stp off
    bridge-fd 0

source /etc/network/interfaces.d/*
EOF
ifquery -i /etc/network/interfaces.skud --list
mv interfaces.skud interfaces
printf '%s\n' 'search skud.test' > /etc/resolv.conf
getent hosts pve-01.skud.test
echo "KVM OK. Management=$mgmt, WAN=$wan. Bridges activate on next boot."
