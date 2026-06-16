$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\common.ps1"

Set-Location (Get-RepoRoot)

Test-CommandAvailable -Name 'docker'
Test-CommandAvailable -Name 'node'
Test-CommandAvailable -Name 'npm'
Test-CommandAvailable -Name 'npx'
Test-CommandAvailable -Name 'flutter'

Invoke-RepoCommand -FilePath 'docker' -Arguments @('info')
Invoke-RepoCommand -FilePath 'npx' -Arguments @('supabase', 'stop', '--no-backup')
Invoke-RepoCommand -FilePath 'npx' -Arguments @('supabase', 'start')
Invoke-RepoCommand -FilePath 'npx' -Arguments @('supabase', 'db', 'reset')

$status = Get-LocalSupabaseStatus
$androidApiUrl = ConvertTo-AndroidHostUrl -ApiUrl $status.ApiUrl

$defines = [ordered]@{
  SUPABASE_URL = $androidApiUrl
  SUPABASE_PUBLISHABLE_KEY = $status.PublishableKey
}
$defineFile = Get-DartDefineFile
Write-Utf8JsonFileAtomic -InputObject $defines -Path $defineFile
Write-LocalStatusMetadata -Status $status

Write-Host 'Supabase local started and reset.'
Write-Host "API URL: $($status.ApiUrl)"
Write-Host "Android API URL via adb reverse: $androidApiUrl"
Write-Host "Studio URL: $($status.StudioUrl)"
Write-Host "Mailpit URL: $($status.MailpitUrl)"
Write-Host "Flutter dart-define file: $defineFile"
