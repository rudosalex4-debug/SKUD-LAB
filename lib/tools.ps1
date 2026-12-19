function Find-LabVMware {
    $cmd = Get-Command vmrun.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    foreach ($path in @('HKLM:\SOFTWARE\WOW6432Node\VMware, Inc.\VMware Workstation', 'HKLM:\SOFTWARE\VMware, Inc.\VMware Workstation')) {
        $dir = Get-ItemPropertyValue -Path $path -Name InstallPath -ErrorAction SilentlyContinue
        if ($dir -and (Test-Path "$dir\vmrun.exe")) { return "$dir\vmrun.exe" }
    }
    foreach ($dir in @('C:\Program Files (x86)\VMware\VMware Workstation', 'C:\Program Files\VMware\VMware Workstation', 'D:\VMware\VMware Workstation')) {
        if (Test-Path "$dir\vmrun.exe") { return "$dir\vmrun.exe" }
    }
    throw 'Добавь папку VMware Workstation с vmrun.exe в PATH.'
}

function Find-LabOpenSSL {
    $cmd = Get-Command openssl.exe -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $git = Get-Command git.exe -ErrorAction SilentlyContinue
    if ($git) {
        $dir = Split-Path -Parent (Split-Path -Parent $git.Source)
        foreach ($file in @("$dir\mingw64\bin\openssl.exe", "$dir\usr\bin\openssl.exe")) {
            if (Test-Path $file) { return $file }
        }
    }
    throw 'Установи Git for Windows или добавь OpenSSL в PATH.'
}
