param(
    [int] $BackendPort = 8082,
    [string] $Device = ''
)
$ErrorActionPreference = 'Stop'

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$wifiIp = (
    ipconfig |
        Select-String -Pattern 'Adresse IPv4.*:\s*(\d+\.\d+\.\d+\.\d+)' |
        ForEach-Object { $_.Matches[0].Groups[1].Value } |
        Where-Object { $_ -like '192.168.*' -or $_ -like '10.*' -or $_ -like '172.*' } |
        Select-Object -First 1
)

if (-not $wifiIp) {
    throw "Impossible de detecter l'adresse IPv4 locale du PC. Passez API_BASE_URL manuellement avec flutter --dart-define."
}

$apiBaseUrl = "http://$wifiIp`:$BackendPort/api"
Write-Host "API mobile: $apiBaseUrl"
Write-Host "Le telephone doit etre sur le meme Wi-Fi que ce PC."

Set-Location $scriptDir
$flutterArgs = @('run', "--dart-define=API_BASE_URL=$apiBaseUrl")
if ($Device.Trim().Length -gt 0) {
    $flutterArgs += @('-d', $Device)
}

flutter @flutterArgs
