$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\common.ps1"

Set-Location (Get-RepoRoot)

Test-CommandAvailable -Name 'flutter'

$started = $true
try {
  $status = Get-LocalSupabaseStatus
  Write-LocalStatusMetadata -Status $status
} catch {
  $started = $false
}

Write-Host "Supabase stack: $(if ($started) { 'started' } else { 'stopped' })"
if ($started) {
  Write-Host "API URL: $($status.ApiUrl)"
  Write-Host "Studio URL: $($status.StudioUrl)"
  Write-Host "Mailpit URL: $($status.MailpitUrl)"
}
Write-Host "Temporary dart-define file: $(Get-DartDefineFile)"
Write-Host 'Flutter devices:'
& flutter devices
if ($LASTEXITCODE -ne 0) {
  throw "flutter devices failed with exit code $LASTEXITCODE"
}
