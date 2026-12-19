. "$PSScriptRoot\lib\lab.ps1"

Wait-LabPort 192.168.100.254 443
& "$lab\lib\ensure-route.ps1"
$vm = Get-LabGuest 120 'access-01'
if (!$vm) {
    Write-Host 'Создание Debian'
    New-LabVM 120
} elseif ($vm.status -eq 'stopped') {
    ssh.exe -F $sshConfig -i $pveKey $pve 'qm start 120'
}

Wait-LabPort 10.50.10.10 22
if (!(Test-Path $certs)) { & "$ansible\certs.ps1" }
if (!(Test-Path "$certs\phone.crt")) { & "$ansible\phone-cert.ps1" 127.0.0.1 }

Write-Host 'Ansible запускает PostgreSQL, Access и Nginx'
& "$ansible\deploy.ps1"
& "$ansible\browser.ps1"
