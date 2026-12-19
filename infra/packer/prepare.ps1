if (Test-Path "$lab\vms\PVE-01") { throw 'Папка старой PVE-01 уже существует.' }
if ((Get-CimInstance Win32_ComputerSystem).HypervisorPresent) {
    throw 'Гипервизор Windows активен. Проверь режим загрузки для VMware.'
}

$env:Path += ";" + (Split-Path -Parent $vmrun)
$env:PACKER_CACHE_DIR = "$lab\images\packer_cache"
python "$lab\lib\images.py"

if (!(Test-Path $pveKey) -and !(Test-Path "$pveKey.pub")) {
    ssh-keygen.exe -q -t ed25519 -N '' -C skud-pve -f $pveKey
}
$env:PKR_VAR_key_path = $pveKey.Replace('\', '/')
$openssl = Find-LabOpenSSL

Push-Location $PSScriptRoot
try {
    packer init .
    $password = Read-Host 'Новый пароль root для Proxmox' -MaskInput
    if (!$password) { throw 'Введи пароль root.' }
    $env:PKR_VAR_password_hash = $password | & $openssl passwd -6 -stdin
    Remove-Variable password
    packer build -on-error=abort .
} finally {
    Remove-Item Env:PKR_VAR_password_hash,Env:PKR_VAR_key_path -ErrorAction SilentlyContinue
    Pop-Location
}
