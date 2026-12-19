#Requires -RunAsAdministrator
param([int]$TunnelId, [ipaddress]$Address)
$ErrorActionPreference = 'Stop'

$ssh = Get-Process -Id $TunnelId
if ($ssh.Path -ne "$env:SystemRoot\System32\OpenSSH\ssh.exe") { throw 'Нужен системный OpenSSH.' }
$ip = $Address.IPAddressToString
$adapter = Get-NetIPAddress -IPAddress $ip -AddressFamily IPv4
$listener = Get-NetTCPConnection -LocalAddress $ip -LocalPort 8443 -State Listen
if ($listener.OwningProcess -ne $TunnelId) { throw 'Порт 8443 не принадлежит туннелю.' }

$rule = "SKUD-Phone-$TunnelId"
New-NetFirewallRule -Name $rule -DisplayName 'SKUD iPhone' -Program $ssh.Path -Direction Inbound -Action Allow -Profile Private,Public -InterfaceAlias $adapter.InterfaceAlias -Protocol TCP -LocalPort 8443 -LocalAddress $ip -RemoteAddress LocalSubnet | Out-Null
try {
    $ssh.WaitForExit()
} finally {
    Remove-NetFirewallRule -Name $rule
}
