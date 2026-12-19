param([ipaddress]$Address, [string]$Directory = "$private\tls")
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
$openssl = Find-LabOpenSSL
Push-Location $Directory
try {
    if (!(Test-Path phone-ca.crt)) {
        if (Test-Path phone-ca.key) { throw 'Проверь файлы phone-ca в .local\tls.' }
        & $openssl req -x509 -newkey rsa:2048 -nodes -days 90 -sha256 -subj '/CN=SKUD Phone Lab' -addext 'basicConstraints=critical,CA:TRUE,pathlen:0' -addext 'keyUsage=critical,keyCertSign,cRLSign' -keyout phone-ca.key -out phone-ca.crt
    }
    & $openssl x509 -in phone-ca.crt -outform DER -out SKUD-Phone.cer
    if ((Test-Path phone.key) -and (Test-Path phone.crt)) {
        $san = & $openssl x509 -in phone.crt -noout -ext subjectAltName
        if (($san[-1]).Trim() -eq "IP Address:$Address") {
            & $openssl verify -purpose sslserver -verify_ip $Address -CAfile phone-ca.crt phone.crt
            return
        }
    }
    @(
        'basicConstraints=critical,CA:FALSE'
        "subjectAltName=IP:$Address"
        'extendedKeyUsage=serverAuth'
        'keyUsage=critical,digitalSignature,keyEncipherment'
    ) | Set-Content phone.ext -Encoding ascii
    & $openssl req -new -newkey rsa:2048 -nodes -subj "/CN=$Address" -keyout phone.key -out phone.csr
    & $openssl x509 -req -in phone.csr -CA phone-ca.crt -CAkey phone-ca.key -CAcreateserial -days 89 -sha256 -extfile phone.ext -out phone.crt
} finally {
    Pop-Location
}
