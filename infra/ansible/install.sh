#!/bin/sh
set -eu
cloud-init status --wait || test "$?" -eq 2
if ! command -v ansible-playbook >/dev/null; then
    sudo apt-get update
    sudo apt-get install -y ansible-core
fi
sudo ansible-playbook -i inventory.ini site.yml
