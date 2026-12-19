param([ValidateSet('110','120')][int]$Id)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
Set-Location $PSScriptRoot
$key = "$private\skud-pve"
$port = Get-Random -Minimum 30000 -Maximum 48000
$env:TF_VAR_api_port = "$port"
$options = "-F ""$sshConfig"" -N -o BatchMode=yes -o ExitOnForwardFailure=yes -i ""$key"" -L 127.0.0.1:$($port):127.0.0.1:8006 root@192.168.100.10"
$tunnel = Start-Process ssh.exe -ArgumentList $options -WindowStyle Hidden -PassThru
try {
    Start-Sleep 3
    $listener = Get-NetTCPConnection -LocalPort $port -LocalAddress 127.0.0.1 -State Listen
    if ($tunnel.HasExited -or $listener.OwningProcess -ne $tunnel.Id) { throw 'Проверь SSH к PVE.' }
    & .\connect.ps1
    $expected = 'proxmox_virtual_environment_vm.firewall'
    $enabled = 'false'
    if ($Id -eq 120) {
        $expected = 'proxmox_virtual_environment_vm.server[0]'
        $enabled = 'true'
    }
    terraform plan -input=false "-var=server_enabled=$enabled" "-out=up.tfplan"
    $plan = terraform show -json up.tfplan | ConvertFrom-Json -AsHashtable
    $changes = @($plan.resource_changes | Where-Object { $_.change.actions -ne 'no-op' })
    if ($changes.Count -ne 1 -or $changes[0].address -ne $expected -or ($changes[0].change.actions -join ',') -ne 'create') {
        throw "Ожидалось только создание VM $Id. Проверь план вручную."
    }
    if ($Id -eq 120) {
        'server_enabled = true' | Set-Content skud.auto.tfvars -Encoding ascii
    }
    terraform apply -input=false up.tfplan
} finally {
    if (!$tunnel.HasExited) { $tunnel.Kill() }
    Remove-Item Env:TF_VAR_api_port,Env:PROXMOX_VE_AUTH_TICKET,Env:PROXMOX_VE_CSRF_PREVENTION_TOKEN -ErrorAction SilentlyContinue
}
