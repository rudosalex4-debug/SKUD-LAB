$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
$env:TF_CLI_CONFIG_FILE = (Resolve-Path '..\infra.tfrc').Path
terraform init -input=false

$port = [int]$env:TF_VAR_api_port
$login = @{ username = 'root@pam'; password = Read-Host 'Пароль PVE-01' -MaskInput }
try {
    $reply = Invoke-RestMethod -Method Post -Uri "https://127.0.0.1:$port/api2/json/access/ticket" -Body $login -SkipCertificateCheck -NoProxy -MaximumRedirection 0
} finally {
    Remove-Variable login
}
if (!$reply.data.ticket -or !$reply.data.CSRFPreventionToken) { throw 'Не удалось получить сессию PVE.' }
$env:PROXMOX_VE_AUTH_TICKET = $reply.data.ticket
$env:PROXMOX_VE_CSRF_PREVENTION_TOKEN = $reply.data.CSRFPreventionToken
