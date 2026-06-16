$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\common.ps1"

Set-Location (Get-RepoRoot)

try {
  $status = Get-LocalSupabaseStatus
} catch {
  throw 'Mailpit/Inbucket is not available because the local Supabase stack is not running. Run tool\local_e2e\start-local.ps1 first.'
}
if (-not $status.MailpitUrl) {
  throw 'Mailpit/Inbucket URL was not detected. Run tool\local_e2e\start-local.ps1 and check Supabase local status.'
}

Start-Process $status.MailpitUrl
