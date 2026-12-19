$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
$dir = (Resolve-Path "$PSScriptRoot\..\..\.local\tls").Path
$ca = [Security.Cryptography.X509Certificates.X509Certificate2]::new("$dir\ca.crt")
$admin = [Security.Cryptography.X509Certificates.X509Certificate2]::new("$dir\admin.crt")

if (!(Test-Path "Cert:\CurrentUser\Root\$($ca.Thumbprint)")) {
    Write-Host 'Windows будет доверять сертификатам SKUD Lab CA для текущего пользователя.'
    $answer = Read-Host 'Введи YES для установки или нажми Enter для пропуска'
    if ($answer -ne 'YES') { return }
    Write-Host 'В окне Windows подтверди установку своего SKUD Lab CA.'
    try {
        certutil.exe -user -addstore Root "$dir\ca.crt"
    } catch {
        throw 'Windows не добавила корень. Открой .local\tls\ca.crt и выбери «Установить сертификат» → «Текущий пользователь» → «Доверенные корневые центры сертификации». Затем повтори .\infra\ansible\browser.ps1'
    }
}

$client = Get-Item "Cert:\CurrentUser\My\$($admin.Thumbprint)" -ErrorAction SilentlyContinue
if (!$client.HasPrivateKey) {
    $password = Read-Host 'Пароль экспорта admin.pfx' -AsSecureString
    Import-PfxCertificate -FilePath "$dir\admin.pfx" -Password $password -CertStoreLocation Cert:\CurrentUser\My | Out-Null
}
Write-Host 'Открой https://10.50.10.10/ и выбери SKUD Admin.'

