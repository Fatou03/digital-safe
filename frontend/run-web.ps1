param(
    [int] $WebPort = 23602,
    [ValidateSet('edge', 'chrome', 'web-server')]
    [string] $Device = 'edge'
)
$ErrorActionPreference = 'Stop'
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
& "$scriptDir\..\scripts\stop-tcp-port.ps1" -Port $WebPort
Set-Location $scriptDir
flutter run -d $Device --web-port=$WebPort --web-hostname=localhost
