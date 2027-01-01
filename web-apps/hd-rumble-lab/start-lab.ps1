param(
  [int]$Port = 4173
)

$ErrorActionPreference = 'Continue'
$env:PORT = "$Port"

$adb = Get-Command adb -ErrorAction SilentlyContinue
if ($adb) {
  $devices = & adb devices 2>$null | Select-String -Pattern "\tdevice$"
  if ($devices) {
    Write-Host "Android device detected via USB. Setting up adb reverse tcp:$Port tcp:$Port..." -ForegroundColor Cyan
    & adb reverse "tcp:$Port" "tcp:$Port" | Out-Null
  } else {
    Write-Host "No USB Android device detected (skipping adb reverse; Wi-Fi LAN URL will still work)." -ForegroundColor Yellow
  }
}

node "$PSScriptRoot\server.mjs"
