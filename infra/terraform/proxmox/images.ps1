$dest = '/var/lib/vz/import'
$ready = ssh.exe -F $sshConfig -i $pveKey $pve 'mkdir -p /var/lib/vz/import && cd /var/lib/vz/import && if test -s skud-opnsense.qcow2 && test -s skud-debian.qcow2; then echo ready; fi'
$debianKey = "$private\skud-debian"
if (!(Test-Path $debianKey) -and !(Test-Path "$debianKey.pub")) {
    ssh-keygen.exe -q -t ed25519 -N '' -C skud-debian -f $debianKey
}
if ($ready -eq 'ready') { return }

$fw = "$lab\images\skud-opnsense.img.bz2"
$os = "$lab\images\skud-debian.part"
if (!(Test-Path $fw) -or !(Test-Path $os)) { python "$lab\lib\images.py" }

scp.exe -F $sshConfig -i $pveKey $fw $os "$PSScriptRoot\import.sh" "$($pve):$dest/"
ssh.exe -F $sshConfig -i $pveKey $pve "cd $dest && sed -i 's/\r$//' import.sh && sh import.sh"
