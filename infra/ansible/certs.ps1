$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
$openssl = Find-LabOpenSSL
$dir = "$private\tls"
if (Test-Path $dir) { throw 'Папка .local\tls уже существует. Проверь готовые сертификаты.' }
New-Item -ItemType Directory -Path $dir | Out-Null
Push-Location $dir
try {
    & $openssl req -x509 -newkey rsa:3072 -nodes -days 730 -subj '/CN=SKUD Lab CA' -addext 'basicConstraints=critical,CA:TRUE,pathlen:0' -addext 'keyUsage=critical,keyCertSign,cRLSign' -keyout ca.key -out ca.crt

    "basicConstraints=critical,CA:FALSE" | Set-Content server.ext -Encoding ascii
    "subjectAltName=IP:10.50.10.10" | Add-Content server.ext -Encoding ascii
    "extendedKeyUsage=serverAuth" | Add-Content server.ext -Encoding ascii
    & $openssl req -new -newkey rsa:2048 -nodes -subj '/CN=access-01' -keyout server.key -out server.csr
    & $openssl x509 -req -in server.csr -CA ca.crt -CAkey ca.key -CAcreateserial -days 365 -extfile server.ext -out server.crt

    "basicConstraints=critical,CA:FALSE" | Set-Content admin.ext -Encoding ascii
    "extendedKeyUsage=clientAuth" | Add-Content admin.ext -Encoding ascii
    & $openssl req -new -newkey rsa:2048 -nodes -subj '/CN=SKUD Admin' -keyout admin.key -out admin.csr
    & $openssl x509 -req -in admin.csr -CA ca.crt -CAkey ca.key -CAcreateserial -days 365 -extfile admin.ext -out admin.crt
    Write-Host 'Задай пароль для переноса сертификата администратора в браузер.'
    & $openssl pkcs12 -export -out admin.pfx -inkey admin.key -in admin.crt -certfile ca.crt -name 'SKUD Admin'
} finally {
    Pop-Location
}
