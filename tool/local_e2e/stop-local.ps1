$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\common.ps1"

Set-Location (Get-RepoRoot)

Test-CommandAvailable -Name 'npx'

$localDir = Get-LocalE2eDir
try {
  Invoke-RepoCommand -FilePath 'npx' -Arguments @('supabase', 'stop', '--no-backup')
} catch {
  Write-Warning (Protect-CommandOutput -Text $_.Exception.Message)
} finally {
  foreach ($fileName in @('supabase.local.json', 'status.local.json')) {
    $path = Join-Path $localDir $fileName
    if (Test-Path $path) {
      Remove-Item -LiteralPath $path -Force
    }
  }
}

Write-Host 'Supabase local stopped. Temporary local E2E files removed.'
