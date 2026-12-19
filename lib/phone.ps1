param([ipaddress]$Address)
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
$key = "$private\skud-debian"
$url = "https://$($Address):8443"
$ssh = "$env:SystemRoot\System32\OpenSSH\ssh.exe"
$forward = "$($Address):8443:127.0.0.1:8443"
$argsSSH = "-F ""$sshConfig"" -N -g -o BatchMode=yes -o IdentitiesOnly=yes -o ExitOnForwardFailure=yes -o ServerAliveInterval=20 -o ServerAliveCountMax=3 -i ""$key"" -L $forward debian@10.50.10.10"
$tunnel = Start-Process $ssh -ArgumentList $argsSSH -WindowStyle Hidden -PassThru
try {
    Start-Sleep 1
    if ($tunnel.HasExited) { throw "Не удалось запустить SSH. Проверь доступ к Debian и порт 8443." }
    Write-Host 'Windows запросит разрешение открыть TCP 8443 для устройств локальной сети на время сеанса.'
    $options = "-NoProfile -File ""$PSScriptRoot\phone-rule.ps1"" -TunnelId $($tunnel.Id) -Address $Address"
    try {
        $firewall = Start-Process "$PSHOME\pwsh.exe" -Verb RunAs -ArgumentList $options -WindowStyle Hidden -PassThru
    } catch {
        throw 'Windows не выдала разрешение на открытие порта. Повтори этап 04.'
    }
    if ($firewall.WaitForExit(1500)) { throw 'Не удалось открыть TCP 8443. Проверь адрес и правило Windows.' }
    Write-Host "Панель   https://10.50.10.10/"
    Write-Host "iPhone   $url/"
    Write-Host "На iPhone передай только $private\tls\SKUD-Phone.cer"
    Write-Host 'Оставь окно открытым. Enter завершит доступ телефона. ВМ продолжат работать.'
    while (!$tunnel.HasExited) {
        if ($firewall.HasExited) { throw 'Правило брандмауэра недоступно. Проверь разрешение Windows на открытие порта 8443.' }
        if ([Console]::KeyAvailable -and [Console]::ReadKey($true).Key -eq 'Enter') { return }
        Start-Sleep -Milliseconds 500
    }
    throw 'Соединение с Debian прервано. Повтори запуск.'
} finally {
    if (!$tunnel.HasExited) { $tunnel.Kill() }
    if ($firewall -and !$firewall.WaitForExit(10000)) { Write-Warning 'Проверь удаление временного правила SKUD iPhone.' }
    elseif ($firewall -and $firewall.ExitCode -ne 0) { Write-Warning 'Проверь правила SKUD iPhone в брандмауэре Windows.' }
}
