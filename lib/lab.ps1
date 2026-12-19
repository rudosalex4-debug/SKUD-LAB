$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true

$lab = Split-Path -Parent $PSScriptRoot
if (!$IsWindows -or $PSVersionTable.PSVersion -lt [version]'7.4') { throw 'Нужен PowerShell 7.4+ на Windows.' }
. "$PSScriptRoot\tools.ps1"
$private = "$lab\.local"
if (!(Test-Path -LiteralPath $private)) {
    New-Item -ItemType Directory -Path $private | Out-Null
}
if ((Get-Item -LiteralPath $private -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {
    throw 'Папка .local должна быть обычным каталогом проекта.'
}
$sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
icacls.exe $private /inheritance:r /grant:r "*$($sid):(OI)(CI)F" | Out-Null
$sshConfig = "$private\ssh_config"
$knownHosts = "$lab\vms\PVE-01\known_hosts".Replace('\','/')
@('Host *', '    IdentitiesOnly yes', '    StrictHostKeyChecking accept-new', "    UserKnownHostsFile ""$knownHosts""") | Set-Content -LiteralPath $sshConfig -Encoding utf8
$env:Path += ";$env:LOCALAPPDATA\Microsoft\WinGet\Links"
$tf = "$lab\infra\terraform\proxmox"
$ansible = "$lab\infra\ansible"
$certs = "$private\tls"
$pve = 'root@192.168.100.10'
$pveKey = "$private\skud-pve"

function Wait-LabPort($Computer, $Port) {
    Write-Host "Жду $Computer, порт $Port"
    for ($i = 0; $i -lt 60; $i++) {
        if (Test-Connection $Computer -TcpPort $Port -Count 1 -TimeoutSeconds 2 -Quiet) { return }
        Start-Sleep 3
    }
    throw "Нет ответа от $Computer. Проверь консоль ВМ."
}

function Get-LabGuest($Id, $Name) {
    $rows = ssh.exe -F $sshConfig -i $pveKey $pve 'pvesh get /nodes/pve-01/qemu --output-format json'
    $vm = $rows | ConvertFrom-Json | Where-Object vmid -eq $Id
    $ids = @()
    if (Test-Path "$tf\terraform.tfstate") {
        $state = Get-Content "$tf\terraform.tfstate" -Raw | ConvertFrom-Json -AsHashtable
        $ids = $state.resources | Where-Object type -eq proxmox_virtual_environment_vm | ForEach-Object { $_.instances.attributes.vm_id }
    }
    if ([bool]$vm -ne ($ids -contains $Id)) { throw "VM $Id и состояние Terraform расходятся. Проверь узел и каталог." }
    if ($vm -and $vm.name -ne $Name) { throw "VM $Id принадлежит другой машине." }
    return $vm
}

function New-LabVM($Id) {
    Push-Location $tf
    try { & "$tf\create.ps1" $Id } finally { Pop-Location }
}
