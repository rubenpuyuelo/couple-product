param(
  [Parameter(Mandatory = $true)][string]$DeviceId,
  [Parameter()][string]$AdbSerial
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\common.ps1"

Set-Location (Get-RepoRoot)

Test-CommandAvailable -Name 'flutter'
Test-CommandAvailable -Name 'adb'

$defineFile = Get-DartDefineFile
if (-not (Test-Path $defineFile)) {
  throw 'Local dart-define file not found. Run tool\local_e2e\start-local.ps1 first.'
}

$devicesOutput = Invoke-RepoCommandCapture -FilePath 'flutter' -Arguments @('devices', '--machine')
try {
  $flutterDevices = $devicesOutput | ConvertFrom-Json
} catch {
  throw 'Could not parse flutter devices --machine output as JSON.'
}

$flutterDevice = @($flutterDevices | Where-Object { $_.id -eq $DeviceId })
if ($flutterDevice.Count -ne 1) {
  throw "Flutter device not found by exact id: $DeviceId`nRun flutter devices and pass one Android device id."
}
if ([string]$flutterDevice[0].targetPlatform -notmatch '^android') {
  throw "Device '$DeviceId' does not appear to be an Android target. adb reverse is only supported for Android devices/emulators."
}

$adbDevicesOutput = Invoke-RepoCommandCapture -FilePath 'adb' -Arguments @('devices')
$adbSerials = @()
foreach ($line in ($adbDevicesOutput -split "`r?`n")) {
  if ($line -match '^(\S+)\s+device$') {
    $adbSerials += $Matches[1]
  }
}

if ($AdbSerial) {
  if ($adbSerials -notcontains $AdbSerial) {
    throw "ADB serial not found by exact id: $AdbSerial`nRun adb devices and pass the matching serial with -AdbSerial."
  }
} elseif ($adbSerials -contains $DeviceId) {
  $AdbSerial = $DeviceId
} else {
  throw @"
Could not safely map Flutter device id '$DeviceId' to an ADB serial.
Run 'adb devices' and pass the exact Android serial with -AdbSerial.
The script does not guess when Flutter and ADB identifiers differ.
"@
}

$metadata = Get-SafeLocalMetadata
$apiPort = Get-ApiPort -ApiUrl $metadata.apiUrl

try {
  Invoke-RepoCommand -FilePath 'adb' -Arguments @('-s', $AdbSerial, 'reverse', "tcp:$apiPort", "tcp:$apiPort")
} catch {
  $safeError = Protect-CommandOutput -Text $_.Exception.Message
  throw @"
Could not configure adb reverse for ADB serial '$AdbSerial' on port $apiPort.
$safeError

For a standard Android emulator without adb reverse, use a temporary local
dart-define file that points SUPABASE_URL at http://10.0.2.2:$apiPort.
For a physical device without adb reverse, use a LAN URL reachable from the
device and allow it through the firewall. Do not hardcode either URL in
application source files.
"@
}

Invoke-RepoCommand -FilePath 'flutter' -Arguments @(
  'run',
  '-d',
  $DeviceId,
  "--dart-define-from-file=$defineFile"
)
