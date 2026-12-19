#Requires -Version 7.4
param([switch]$KeepKeys, [switch]$WhatIf)

$ErrorActionPreference = 'Stop'
if (!$IsWindows) { throw 'Запусти в PowerShell 7 на Windows.' }
$root = $PSScriptRoot
$vm = "$root\vms\PVE-01"
$vmx = "$vm\PVE-01.vmx"
$tf = "$root\infra\terraform\proxmox"
$localDir = "$root\.local"

function Check-Path($path) {
    $item = Get-Item -LiteralPath $path -Force
    if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
        throw "Обнаружена ссылка: $path"
    }
}

foreach ($path in @($root,"$root\01-proxmox.ps1","$root\lib","$root\lib\tools.ps1","$root\vms","$root\infra","$root\infra\terraform",$tf,"$tf\firewall.tf")) {
    Check-Path $path
}
. "$root\lib\tools.ps1"
$vmrun = Find-LabVMware

function Get-RunningVMs {
    $rows = & $vmrun -T ws list
    if ($LASTEXITCODE -ne 0 -or !$rows) { throw 'VMware не вернула список машин.' }
    $rows | Where-Object { $_ -match '\.vmx$' }
}

function Check-Deployment {
    if (Test-Path -LiteralPath "$tf\.terraform.tfstate.lock.info") { throw 'Дождись завершения Terraform.' }
    if (Get-Process -Name packer -ErrorAction SilentlyContinue) { throw 'Дождись завершения Packer.' }
    $tunnels = Get-CimInstance Win32_Process -Filter "Name='ssh.exe'"
    foreach ($tunnel in $tunnels) {
        if ($tunnel.CommandLine -and $tunnel.CommandLine.Contains("$localDir\ssh_config", [StringComparison]::OrdinalIgnoreCase)) {
            throw 'Нажми Enter в окне 04-phone.ps1 и дождись завершения SSH проекта.'
        }
    }
}

Check-Deployment
$targets = @()
if (Test-Path -LiteralPath $vm) {
    Check-Path $vm
    Check-Path $vmx
    $config = Get-Content -LiteralPath $vmx -Raw
    if ($config -notmatch '(?im)^displayName\s*=\s*"PVE-01"\s*$' -or
        $config -notmatch '(?im)^scsi0:0.fileName\s*=\s*"disk\.vmdk"\s*$') {
        throw 'Конфигурация не соответствует PVE-01 проекта.'
    }
    $targets += $vm
}

if ((Test-Path "$tf\terraform.tfstate.d") -or (Test-Path "$tf\.terraform\environment")) {
    throw 'Обнаружены дополнительные рабочие пространства Terraform.'
}
foreach ($name in 'terraform.tfstate','terraform.tfstate.backup','skud.auto.tfvars','tfplan','up.tfplan','firewall.tfplan','server.tfplan') {
    $file = "$tf\$name"
    if (!(Test-Path -LiteralPath $file)) { continue }
    Check-Path $file
    if ($name -like 'terraform.tfstate*' -and (Get-Item -LiteralPath $file).Length) {
        $state = Get-Content -LiteralPath $file -Raw | ConvertFrom-Json -AsHashtable
        foreach ($resource in $state.resources) {
            if ($resource.type -ne 'proxmox_virtual_environment_vm' -or $resource.name -notin 'firewall','server') {
                throw "Посторонние ресурсы в $file"
            }
        }
    }
    $targets += $file
}
if (Test-Path -LiteralPath $localDir) {
    Check-Path $localDir
    $names = @('apikey.txt','ssh_config')
    if (!$KeepKeys) { $names += @('skud-pve','skud-pve.pub','skud-debian','skud-debian.pub','tls') }
    foreach ($name in $names) {
        $path = "$localDir\$name"
        if (Test-Path -LiteralPath $path) {
            Check-Path $path
            $targets += $path
        }
    }
}

if (!$targets.Count) { Write-Host 'Стенд уже удалён.'; return }
$running = @(Get-RunningVMs)
if ($running -contains $vmx) { Write-Host "Будет остановлена $vmx" }
Write-Host 'Безвозвратное удаление, включая все ВМ и данные внутри PVE-01:'
$targets | ForEach-Object { Write-Host $_ }
if ($WhatIf) { return }
if ((Read-Host 'Введи PVE-01 для удаления') -cne 'PVE-01') { return }

Check-Deployment
if (@(Get-RunningVMs) -contains $vmx) {
    if ($targets -notcontains $vm) { throw 'Проверь каталог PVE-01.' }
    Check-Path "$vm\known_hosts"
    Check-Path "$localDir\skud-pve"
    Write-Host 'Штатное выключение Proxmox и вложенных ВМ'
    $hostsFile = "$vm/known_hosts".Replace('\','/')
    & ssh.exe -F none -o BatchMode=yes -o IdentitiesOnly=yes -o StrictHostKeyChecking=yes -o ConnectTimeout=8 -o "UserKnownHostsFile=`"$hostsFile`"" -i "$localDir\skud-pve" root@192.168.100.10 'test "$(hostname -s)" = pve-01 && systemctl --no-block poweroff'
    if ($LASTEXITCODE -ne 0) { throw 'Выключи PVE-01 через Proxmox и повтори команду.' }
    for ($i=0; $i -lt 100; $i++) {
        Start-Sleep -Seconds 3
        if (@(Get-RunningVMs) -notcontains $vmx) { break }
    }
    Start-Sleep -Seconds 3
}

Check-Deployment
if (@(Get-RunningVMs) -contains $vmx) { throw 'PVE-01 ещё работает.' }
foreach ($process in (Get-CimInstance Win32_Process -Filter "Name LIKE 'vmware-vmx%.exe'")) {
    if (!$process.CommandLine -or $process.CommandLine -match 'PVE-01\.vmx') {
        throw 'VMware ещё использует PVE-01 или не удалось определить путь ВМ.'
    }
}
foreach ($path in $targets) {
    Check-Path $path
    if (Test-Path -LiteralPath $path -PathType Container) {
        if ($path -notin @($vm,"$localDir\tls")) { throw "Неожиданный каталог $path" }
        foreach ($entry in (Get-ChildItem -LiteralPath $path -Recurse -Force)) {
            Check-Path $entry.FullName
            if ($entry.PSIsContainer -and $entry.Extension -ne '.lck') { throw "Проверь каталог $entry" }
            if ($entry.Extension -eq '.vmx' -and $entry.FullName -ne $vmx) { throw "Другая ВМ: $entry" }
            if (!$entry.PSIsContainer -and $entry.Extension -in '.vmdk','.vmx','.vmem','.vmss') {
                $handle = [IO.File]::Open($entry.FullName,'Open','Read','None')
                $handle.Dispose()
            }
        }
    }
}
if (@(Get-RunningVMs) -contains $vmx) { throw 'PVE-01 запущена.' }
foreach ($path in $targets) {
    Remove-Item -LiteralPath $path -Recurse -Force
}
Write-Host 'Стенд удалён. Для новой установки запусти .\01-proxmox.ps1 -Build'
