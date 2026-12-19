$ErrorActionPreference = 'Stop'
$base = Split-Path -Parent $PSScriptRoot
$old = "$base\vms\PVE-01"
$stateDir = "$base\infra\terraform\proxmox"
$name = 'previous-' + (Get-Date -Format 'yyyyMMdd-HHmmss')
$backup = "$base\vms\$name"

foreach ($path in @($base, "$base\vms", $old, "$base\infra", "$base\infra\terraform", $stateDir)) {
    $folder = Get-Item -LiteralPath $path
    if ($folder.FullName -ne $path -or ($folder.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Проверь путь $path. Перенос отменён."
    }
}
if (Test-Path -LiteralPath $backup) { throw 'Папка архива занята.' }
if (!(Test-Path -LiteralPath "$old\PVE-01.vmx")) { throw 'Не найден PVE-01.vmx.' }
if (!(Test-Path -LiteralPath "$base\images\proxmox-ve_9.3-1.iso")) { throw 'Не найден ISO Proxmox.' }
if (Get-ChildItem -LiteralPath $old -Force | Where-Object Extension -in '.lck','.vmss','.vmem') {
    throw 'PVE-01 работает или приостановлена. Заверши работу через Shutdown и дождись Powered off. Не удаляй блокировки.'
}
if (Test-Path -LiteralPath "$stateDir\.terraform.tfstate.lock.info") { throw 'Заверши текущую операцию Terraform.' }
if ((Test-Path "$stateDir\terraform.tfstate.d") -or (Test-Path "$stateDir\.terraform\environment")) {
    throw 'Обнаружены рабочие пространства Terraform. Проверь состояние вручную.'
}
$running = & $vmrun -T ws list
if ($LASTEXITCODE -ne 0 -or $running -match 'PVE-01\.vmx$') { throw 'Проверь, что PVE-01 выключена.' }
if (Test-Connection 192.168.100.10 -TcpPort 8006 -Quiet -Count 1) { throw 'Узел Proxmox ещё отвечает.' }

$files = Get-ChildItem -LiteralPath $stateDir -Force -File | Where-Object {
    $_.Name -in 'terraform.tfstate','terraform.tfstate.backup','skud.auto.tfvars','tfplan' -or $_.Extension -eq '.tfplan'
}
if (Test-Path -LiteralPath "$old\saved-terraform") { throw 'Проверь предыдущую копию состояния.' }
Write-Host "Сохраняю старую PVE-01 и состояние Terraform в $backup"
Rename-Item -LiteralPath $old -NewName $name
New-Item -Path "$backup\saved-terraform" -ItemType Directory | Out-Null
foreach ($file in $files) {
    Move-Item -LiteralPath $file.FullName -Destination "$backup\saved-terraform"
}
Write-Host 'Старый стенд сохранён. Другие ВМ, образы, сертификаты и ключи остаются на месте.'
