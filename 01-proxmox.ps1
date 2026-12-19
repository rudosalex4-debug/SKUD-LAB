param([switch]$Build, [switch]$Fresh, [switch]$Clean, [switch]$Bundle)
. "$PSScriptRoot\lib\lab.ps1"

if ($Bundle) {
    if ($Clean -or $Fresh -or $Build) { throw 'Для ZIP используй только -Bundle.' }
    python "$lab\lib\images.py" --bundle
    return
}

$vmrun = Find-LabVMware
$vmx = "$lab\vms\PVE-01\PVE-01.vmx"
if ($Clean) {
    if ($Fresh) { throw 'Выбери один режим очистки.' }
    & "$lab\lib\clean.ps1"
    if (!$Build) { return }
}
if ($Fresh) {
    & "$lab\lib\archive.ps1"
    $Build = $true
}

$running = & $vmrun -T ws list
if ($running -notcontains $vmx) {
    if ($running -match 'PVE-01\.vmx$') { throw 'Выключи старую PVE-01.' }
    if (Test-Connection 192.168.100.10 -TcpPort 8006 -Quiet -Count 1) { throw 'Адрес PVE уже занят.' }

    if (!(Test-Path $vmx)) {
        if (!$Build) { throw 'Для первой установки запусти .\01-proxmox.ps1 -Build' }
        if (Test-Path "$tf\terraform.tfstate") { throw 'Есть состояние Terraform без PVE. Проверь папку vms.' }
        Write-Host 'Установка Proxmox'
        & "$lab\infra\packer\prepare.ps1"
    }
    & $vmrun -T ws start $vmx gui
}

Wait-LabPort 192.168.100.10 22
Wait-LabPort 192.168.100.10 8006
$fw = Get-LabGuest 110 'fw-01'
if (!$fw) {
    if (!$Build) { throw 'Для создания VM 110 запусти .\01-proxmox.ps1 -Build' }
    Write-Host 'Создание OPNsense'
    & "$tf\images.ps1"
    New-LabVM 110
} elseif ($fw.status -eq 'stopped') {
    ssh.exe -F $sshConfig -i $pveKey $pve 'qm start 110'
}
Write-Host 'Proxmox   https://192.168.100.10:8006   →   VM 110   →   Console'
