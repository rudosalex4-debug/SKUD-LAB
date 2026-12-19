$ErrorActionPreference = 'Stop'
$network = Get-NetIPAddress -IPAddress 192.168.100.1 -AddressFamily IPv4
if ($network.InterfaceAlias -notlike '*VMnet2') { throw 'Проверь адрес Windows на VMnet2.' }
$route = Get-NetRoute -DestinationPrefix '10.50.10.10/32' -ErrorAction SilentlyContinue
if (!$route) {
    New-NetRoute -DestinationPrefix '10.50.10.10/32' -InterfaceIndex $network.InterfaceIndex -NextHop '192.168.100.254' -PolicyStore ActiveStore
} elseif ($route.NextHop -ne '192.168.100.254') {
    throw 'Уже есть маршрут через другой шлюз.'
}
Get-NetRoute -DestinationPrefix '10.50.10.10/32'
