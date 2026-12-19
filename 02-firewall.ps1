param([string]$KeyFile = "$PSScriptRoot\.local\apikey.txt")
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true

if (!(Test-Path -LiteralPath $KeyFile -PathType Leaf)) {
    throw "Сохрани ключ из OPNsense → System → Access → Users в $KeyFile"
}

python "$PSScriptRoot\infra\opnsense\firewall.py" $KeyFile
Write-Host 'Дальше запусти .\03-server.ps1'
