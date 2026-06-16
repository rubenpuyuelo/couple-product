$ErrorActionPreference = 'Stop'

function Get-RepoRoot {
  $root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
  return $root.Path
}

function Invoke-RepoCommand {
  param(
    [Parameter(Mandatory = $true)][string]$FilePath,
    [Parameter()][string[]]$Arguments = @()
  )

  Push-Location (Get-RepoRoot)
  $previousErrorActionPreference = $ErrorActionPreference
  try {
    $ErrorActionPreference = 'Continue'
    $output = & $FilePath @Arguments 2>&1
    if ($LASTEXITCODE -ne 0) {
      $safeOutput = Protect-CommandOutput -Text ($output -join "`n")
      throw "Command failed with exit code ${LASTEXITCODE}: $FilePath $($Arguments -join ' ')`n$safeOutput"
    }
  } finally {
    $ErrorActionPreference = $previousErrorActionPreference
    Pop-Location
  }
}

function Invoke-RepoCommandCapture {
  param(
    [Parameter(Mandatory = $true)][string]$FilePath,
    [Parameter()][string[]]$Arguments = @()
  )

  Push-Location (Get-RepoRoot)
  $previousErrorActionPreference = $ErrorActionPreference
  try {
    $ErrorActionPreference = 'Continue'
    $output = & $FilePath @Arguments 2>&1
    if ($LASTEXITCODE -ne 0) {
      $safeOutput = Protect-CommandOutput -Text ($output -join "`n")
      throw "Command failed with exit code ${LASTEXITCODE}: $FilePath $($Arguments -join ' ')`n$safeOutput"
    }
  } finally {
    $ErrorActionPreference = $previousErrorActionPreference
    Pop-Location
  }
  return ($output -join "`n")
}

function Write-Utf8JsonFileAtomic {
  param(
    [Parameter(Mandatory = $true)]$InputObject,
    [Parameter(Mandatory = $true)][string]$Path
  )

  $resolvedParent = Resolve-Path (Split-Path -Parent $Path)
  $fileName = Split-Path -Leaf $Path
  $targetPath = Join-Path $resolvedParent.Path $fileName
  $tempPath = Join-Path $resolvedParent.Path "$fileName.tmp"
  $json = $InputObject | ConvertTo-Json
  $encoding = [System.Text.UTF8Encoding]::new($false)

  try {
    [System.IO.File]::WriteAllText($tempPath, $json, $encoding)
    Move-Item -LiteralPath $tempPath -Destination $targetPath -Force
  } catch {
    if (Test-Path $tempPath) {
      Remove-Item -LiteralPath $tempPath -Force
    }
    throw
  }
}

function Protect-CommandOutput {
  param([Parameter(Mandatory = $true)][string]$Text)

  $safe = $Text
  $safe = $safe -replace 'sb_publishable_[A-Za-z0-9_-]+', '<redacted-publishable-key>'
  $safe = $safe -replace 'sb_secret_[A-Za-z0-9_-]+', '<redacted-secret-key>'
  $safe = $safe -replace 'eyJ[A-Za-z0-9._-]+', '<redacted-jwt>'
  $safe = $safe -replace 'postgresql://([^:@]+):([^@]+)@', 'postgresql://$1:<redacted>@'
  $safe = $safe -replace '(?i)(Secret Key\s*[|:=]\s*)[A-Za-z0-9._-]+', '$1<redacted>'
  $safe = $safe -replace '(?i)(Access Key\s*[|:=]\s*)[A-Za-z0-9._-]+', '$1<redacted>'
  return $safe
}

function Test-CommandAvailable {
  param([Parameter(Mandatory = $true)][string]$Name)

  if (-not (Get-Command $Name -ErrorAction SilentlyContinue)) {
    throw "Required command not found on PATH: $Name"
  }
}

function Get-LocalE2eDir {
  $dir = Join-Path (Get-RepoRoot) '.dart_tool\local_e2e'
  New-Item -ItemType Directory -Force -Path $dir | Out-Null
  return $dir
}

function Get-DartDefineFile {
  return Join-Path (Get-LocalE2eDir) 'supabase.local.json'
}

function Get-StatusMetadataFile {
  return Join-Path (Get-LocalE2eDir) 'status.local.json'
}

function Get-JsonPropertyValue {
  param(
    [Parameter(Mandatory = $true)]$InputObject,
    [Parameter(Mandatory = $true)][string[]]$Names
  )

  if ($null -eq $InputObject) {
    return $null
  }

  if ($InputObject -is [System.Collections.IEnumerable] -and
      $InputObject -isnot [string] -and
      $InputObject -isnot [pscustomobject]) {
    foreach ($item in $InputObject) {
      $value = Get-JsonPropertyValue -InputObject $item -Names $Names
      if ($value) {
        return $value
      }
    }
    return $null
  }

  $properties = $InputObject.PSObject.Properties
  foreach ($property in $properties) {
    $normalized = ($property.Name -replace '[^a-zA-Z0-9]', '').ToLowerInvariant()
    foreach ($name in $Names) {
      $expected = ($name -replace '[^a-zA-Z0-9]', '').ToLowerInvariant()
      if ($normalized -eq $expected -and $property.Value) {
        return [string]$property.Value
      }
    }
  }

  foreach ($property in $properties) {
    $value = Get-JsonPropertyValue -InputObject $property.Value -Names $Names
    if ($value) {
      return $value
    }
  }

  return $null
}

function Get-SupabaseStatusJson {
  $raw = Invoke-RepoCommandCapture -FilePath 'npx' -Arguments @('supabase', 'status', '-o', 'json')
  $start = $raw.IndexOf('{')
  $end = $raw.LastIndexOf('}')
  if ($start -lt 0 -or $end -lt $start) {
    throw "Supabase status did not include a JSON object."
  }
  $json = $raw.Substring($start, $end - $start + 1)
  return $json | ConvertFrom-Json
}

function Test-LocalHttpUrl {
  param(
    [Parameter(Mandatory = $true)][string]$Url,
    [Parameter(Mandatory = $true)][string]$Name
  )

  try {
    $uri = [Uri]$Url
  } catch {
    throw "${Name} is not a valid URL."
  }

  if ($uri.Scheme -notin @('http', 'https')) {
    throw "${Name} must use http or https."
  }

  $hostName = $uri.Host.ToLowerInvariant()
  if ($hostName -notin @('localhost', '127.0.0.1', '::1', '[::1]')) {
    throw "${Name} must be a local URL."
  }

  return $uri.AbsoluteUri.TrimEnd('/')
}

function Get-LocalSupabaseStatus {
  $status = Get-SupabaseStatusJson
  $apiUrl = Get-JsonPropertyValue -InputObject $status -Names @('api_url', 'API URL', 'API_URL')
  $publishableKey = Get-JsonPropertyValue -InputObject $status -Names @(
    'publishable_key',
    'publishable key',
    'SUPABASE_PUBLISHABLE_KEY'
  )
  $anonKey = Get-JsonPropertyValue -InputObject $status -Names @(
    'anon_key',
    'anon key',
    'SUPABASE_ANON_KEY'
  )
  $studioUrl = Get-JsonPropertyValue -InputObject $status -Names @('studio_url', 'Studio URL')
  $mailpitUrl = Get-JsonPropertyValue -InputObject $status -Names @(
    'mailpit_url',
    'Mailpit URL',
    'inbucket_url',
    'Inbucket URL',
    'Email testing URL'
  )

  if (-not $apiUrl) {
    throw 'Could not detect local Supabase API URL from supabase status JSON.'
  }
  $apiUrl = Test-LocalHttpUrl -Url $apiUrl -Name 'Supabase API URL'

  if ($studioUrl) {
    $studioUrl = Test-LocalHttpUrl -Url $studioUrl -Name 'Supabase Studio URL'
  }
  if ($mailpitUrl) {
    $mailpitUrl = Test-LocalHttpUrl -Url $mailpitUrl -Name 'Mailpit URL'
  }

  $supabaseKey = $publishableKey
  if (-not $supabaseKey) {
    $supabaseKey = $anonKey
  }
  if (-not $supabaseKey) {
    throw 'Could not detect local Supabase publishable key or compatible anon key from supabase status JSON.'
  }
  if ($supabaseKey -match '^sb_secret_' -or $supabaseKey -match '(?i)service') {
    throw 'Supabase status returned a non-public key where a publishable/anon key was expected.'
  }

  return [pscustomobject]@{
    ApiUrl = $apiUrl
    PublishableKey = $supabaseKey
    StudioUrl = $studioUrl
    MailpitUrl = $mailpitUrl
  }
}

function ConvertTo-AndroidHostUrl {
  param([Parameter(Mandatory = $true)][string]$ApiUrl)

  $uri = [Uri]$ApiUrl
  $builder = [System.UriBuilder]::new($uri)
  $builder.Host = '127.0.0.1'
  return $builder.Uri.AbsoluteUri.TrimEnd('/')
}

function Get-ApiPort {
  param([Parameter(Mandatory = $true)][string]$ApiUrl)

  $uri = [Uri]$ApiUrl
  if ($uri.Port -le 0) {
    throw "Could not detect API port from URL: $ApiUrl"
  }
  return $uri.Port
}

function Write-LocalStatusMetadata {
  param([Parameter(Mandatory = $true)]$Status)

  $metadata = [ordered]@{
    apiUrl = $Status.ApiUrl
    studioUrl = $Status.StudioUrl
    mailpitUrl = $Status.MailpitUrl
    generatedAtUtc = (Get-Date).ToUniversalTime().ToString('o')
  }
  Write-Utf8JsonFileAtomic -InputObject $metadata -Path (Get-StatusMetadataFile)
}

function Get-SafeLocalMetadata {
  $metadataFile = Get-StatusMetadataFile
  if (-not (Test-Path $metadataFile)) {
    throw 'Local Supabase metadata not found. Run tool\local_e2e\start-local.ps1 first.'
  }
  return Get-Content -Raw $metadataFile | ConvertFrom-Json
}

function Format-SecretPreview {
  param([Parameter(Mandatory = $true)][string]$Secret)

  if ($Secret.Length -le 12) {
    return '<redacted>'
  }
  return "$($Secret.Substring(0, 6))...$($Secret.Substring($Secret.Length - 4))"
}
