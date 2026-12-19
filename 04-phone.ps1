param([ipaddress]$Address)
. "$PSScriptRoot\lib\lab.ps1"

if (!$Address) {
    $net = @(Get-NetIPConfiguration | Where-Object {
        $_.NetAdapter.HardwareInterface -and $_.IPv4DefaultGateway -and $_.NetProfile.NetworkCategory -in 'Private','Public'
    })
    if ($net.Count -ne 1) { throw 'Укажи IPv4 ноутбука в сети iPhone через -Address.' }
    $Address = $net[0].IPv4Address[0].IPAddress
}
$adapter = Get-NetIPAddress -IPAddress $Address.IPAddressToString -AddressFamily IPv4
$network = Get-NetConnectionProfile -InterfaceIndex $adapter.InterfaceIndex
if ($network.NetworkCategory -notin 'Private','Public') { throw 'Для мобильного входа нужен профиль Private или Public.' }

Write-Host 'Обновляю сертификат мобильного входа Nginx'
$key = "$private\skud-debian"
$server = 'debian@10.50.10.10'
& "$ansible\phone-cert.ps1" $Address
scp.exe -F $sshConfig -i $key "$certs\phone.crt" "$certs\phone.key" "$($server):skud/tls/"
ssh.exe -F $sshConfig -i $key $server 'sudo install -m 600 skud/tls/phone.crt skud/tls/phone.key /opt/skud/tls/ && sudo docker compose --project-directory /opt/skud exec -T nginx nginx -s reload'

& "$lab\lib\phone.ps1" $Address
