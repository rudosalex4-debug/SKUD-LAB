$ErrorActionPreference = 'Stop'
$route = Get-NetRoute -DestinationPrefix '10.50.10.10/32' -ErrorAction SilentlyContinue
if ($route) {
    if ($route.NextHop -ne '192.168.100.254' -or $route.InterfaceAlias -notlike '*VMnet2') {
        throw 'Маршрут к Debian уже существует через другой шлюз или интерфейс. Проверь VMnet2.'
    }
    Write-Host 'Маршрут к Debian уже есть.'
    return
}

Write-Host 'Windows запросит разрешение добавить маршрут к 10.50.10.10 через 192.168.100.254.'
$file = "$lab\infra\opnsense\route.ps1"
$options = "-NoProfile -File ""$file"""
try {
    $job = Start-Process "$PSHOME\pwsh.exe" -Verb RunAs -ArgumentList $options -WindowStyle Hidden -Wait -PassThru
} catch {
    throw 'Windows не выдала разрешение на добавление маршрута. Повтори этап 03.'
}
if ($job.ExitCode -ne 0) { throw 'Не удалось добавить маршрут. Проверь VMnet2 и адрес Windows 192.168.100.1.' }
Write-Host 'Маршрут к Debian добавлен.'
