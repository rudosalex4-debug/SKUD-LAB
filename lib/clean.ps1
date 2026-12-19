$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$vm = "$root\vms\PVE-01"
$stateDir = "$root\infra\terraform\proxmox"

foreach ($path in @($root, "$root\vms", $vm, "$root\infra", "$root\infra\terraform", $stateDir)) {
    $dir = Get-Item -LiteralPath $path -Force
    if (!$dir.PSIsContainer -or $dir.FullName -ne $path -or ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Проверь каталог $path. Очистка отменена."
    }
}

function Confirm-LabOffline {
    $running = & $vmrun -T ws list
    if ($LASTEXITCODE -ne 0 -or $running -contains "$vm\PVE-01.vmx") { throw 'Сначала выключи PVE-01.' }
    $items = Get-ChildItem -LiteralPath $vm -Force
    if ($items | Where-Object Extension -in '.lck','.vmss','.vmem') {
        throw 'ВМ работает или приостановлена. Дождись Powered off. Не удаляй блокировки.'
    }
    if ($items | Where-Object { $_.PSIsContainer -or ($_.Attributes -band [IO.FileAttributes]::ReparsePoint) }) {
        throw 'В каталоге ВМ есть подкаталог или ссылка. Проверь содержимое вручную.'
    }
    if (Test-Path -LiteralPath "$stateDir\.terraform.tfstate.lock.info") { throw 'Дождись завершения Terraform.' }
    if (Test-Connection 192.168.100.10 -TcpPort 8006 -Quiet -Count 1) { throw 'Proxmox ещё отвечает.' }
}

Confirm-LabOffline
$vmx = Get-Content -LiteralPath "$vm\PVE-01.vmx" -Raw
if ($vmx -notmatch '(?im)^displayname\s*=\s*"PVE-01"\s*$' -or $vmx -notmatch '(?im)^scsi0:0.filename\s*=\s*"disk\.vmdk"\s*$') {
    throw 'В каталоге другая конфигурация VMware.'
}
if ((Test-Path "$stateDir\terraform.tfstate.d") -or (Test-Path "$stateDir\.terraform\environment")) {
    throw 'Проверь дополнительные рабочие пространства Terraform.'
}
$stateFiles = Get-ChildItem -LiteralPath $stateDir -Force -File | Where-Object {
    $_.Name -in 'terraform.tfstate','terraform.tfstate.backup','skud.auto.tfvars','tfplan' -or $_.Extension -eq '.tfplan'
}
foreach ($file in $stateFiles) {
    if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Обнаружена ссылка в файлах состояния.' }
    if ($file.Name -like 'terraform.tfstate*') {
        $state = Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json -AsHashtable
        foreach ($resource in $state.resources) {
            if ($resource.type -ne 'proxmox_virtual_environment_vm' -or $resource.name -notin 'firewall','server') {
                throw 'Состояние содержит посторонние ресурсы.'
            }
        }
    }
}

Write-Host "Будет безвозвратно удалена папка $vm со всем содержимым."
Write-Host 'Это включает виртуальный диск, все вложенные ВМ, их настройки и данные.'
$stateFiles | ForEach-Object { Write-Host $_.FullName }
if ((Read-Host 'Для удаления без копии введи PVE-01') -cne 'PVE-01') {
    throw 'Очистка отменена.'
}

Confirm-LabOffline
Remove-Item -LiteralPath $vm -Recurse -Force
foreach ($file in $stateFiles) {
    Remove-Item -LiteralPath $file.FullName -Force
}
Write-Host 'PVE-01 и локальное состояние её виртуальных машин удалены.'
