# auto-email shared helpers. Dot-source from every tools/*.ps1 script.
#
# Usage: . (Join-Path $PSScriptRoot "_lib.ps1")

Set-StrictMode -Version Latest

$script:AutoEmailRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$script:AutoEmailManifestPath = Join-Path $PSScriptRoot "setup-manifest.json"
$script:AutoEmailStatePath = Join-Path $PSScriptRoot "provision-state.json"
$script:AutoEmailManifestCache = $null
$script:AutoEmailSupportedManifestVersion = '2.0'

# When set true (e.g., by setup.ps1 -NonInteractive), interactive prompts that
# have a safe default auto-accept it. Prompts that have no safe default still
# block on Read-Host — there is no safe way to default an email address or UPN.
$script:AutoEmailNonInteractive = $false

function Set-AutoEmailNonInteractive {
  param([bool]$Enabled)
  $script:AutoEmailNonInteractive = $Enabled
}

function Get-AutoEmailRoot { $script:AutoEmailRoot }
function Get-AutoEmailToolsDir { $PSScriptRoot }

function Get-AutoEmailManifest {
  if ($null -ne $script:AutoEmailManifestCache) { return $script:AutoEmailManifestCache }
  if (-not (Test-Path -LiteralPath $script:AutoEmailManifestPath)) {
    throw "setup-manifest.json missing at $($script:AutoEmailManifestPath)"
  }
  $parsed = Get-Content -Raw -LiteralPath $script:AutoEmailManifestPath | ConvertFrom-Json
  if (-not $parsed.PSObject.Properties.Match('schemaVersion').Count) {
    throw "setup-manifest.json missing schemaVersion."
  }
  if ($parsed.schemaVersion -ne $script:AutoEmailSupportedManifestVersion) {
    throw "setup-manifest.json schemaVersion '$($parsed.schemaVersion)' is not supported by these scripts (expected '$($script:AutoEmailSupportedManifestVersion)')."
  }
  $script:AutoEmailManifestCache = $parsed
  return $parsed
}

function Get-AutoEmailState {
  if (-not (Test-Path -LiteralPath $script:AutoEmailStatePath)) {
    return [pscustomobject]@{ phases = [pscustomobject]@{} }
  }

  try {
    $state = Get-Content -Raw -LiteralPath $script:AutoEmailStatePath | ConvertFrom-Json
  } catch {
    throw "Could not read provision-state.json: $($_.Exception.Message)"
  }

  if ($null -eq $state) {
    $state = [pscustomobject]@{}
  }
  if (-not $state.PSObject.Properties.Match('phases').Count -or $null -eq $state.phases) {
    $state | Add-Member -NotePropertyName phases -NotePropertyValue ([pscustomobject]@{})
  }
  return $state
}

function Save-AutoEmailState($State) {
  $json = $State | ConvertTo-Json -Depth 10
  Set-Content -LiteralPath $script:AutoEmailStatePath -Value $json -Encoding UTF8
}

function Set-AutoEmailStateValue {
  param(
    [Parameter(Mandatory)][string]$Path,
    [Parameter(Mandatory)]$Value
  )
  $state = Get-AutoEmailState
  $segments = $Path -split '\.'
  $node = $state
  for ($i = 0; $i -lt $segments.Count - 1; $i++) {
    $seg = $segments[$i]
    if (-not $node.PSObject.Properties.Match($seg).Count) {
      $node | Add-Member -NotePropertyName $seg -NotePropertyValue ([pscustomobject]@{})
    }
    $node = $node.$seg
  }
  $leaf = $segments[-1]
  if ($node.PSObject.Properties.Match($leaf).Count) {
    $node.$leaf = $Value
  } else {
    $node | Add-Member -NotePropertyName $leaf -NotePropertyValue $Value
  }
  Save-AutoEmailState $state
}

function Get-AutoEmailStateValue {
  param([Parameter(Mandatory)][string]$Path)
  $state = Get-AutoEmailState
  $node = $state
  foreach ($seg in ($Path -split '\.')) {
    if ($null -eq $node) { return $null }
    if (-not $node.PSObject.Properties.Match($seg).Count) { return $null }
    $node = $node.$seg
  }
  $node
}

function Test-AutoEmailPhaseDone {
  param([Parameter(Mandatory)][string]$Phase)
  $val = Get-AutoEmailStateValue "phases.$Phase.completedAt"
  return [bool]$val
}

function Set-AutoEmailPhaseDone {
  param([Parameter(Mandatory)][string]$Phase)
  Set-AutoEmailStateValue -Path "phases.$Phase.completedAt" -Value (Get-Date -Format "o")
}

function Write-AutoEmailHeader {
  param([Parameter(Mandatory)][string]$Title)
  Write-Host ""
  Write-Host "== $Title ==" -ForegroundColor Cyan
}

function Write-AutoEmailStep {
  param([Parameter(Mandatory)][string]$Message)
  Write-Host "  [+] $Message" -ForegroundColor Green
}

function Write-AutoEmailSkip {
  param([Parameter(Mandatory)][string]$Message)
  Write-Host "  [=] $Message (already exists)" -ForegroundColor DarkGray
}

function Write-AutoEmailWarn {
  param([Parameter(Mandatory)][string]$Message)
  Write-Host "  [!] $Message" -ForegroundColor Yellow
}

function Write-AutoEmailFail {
  param(
    [Parameter(Mandatory)][string]$Message,
    [string]$FallbackSection
  )
  Write-Host "  [X] FAILED: $Message" -ForegroundColor Red
  if ($FallbackSection) {
    Write-Host "      Fallback: complete this step manually using SETUP.md $FallbackSection" -ForegroundColor Yellow
  }
}

function Test-AutoEmailExecutionPolicy {
  # The effective policy is what actually applies — Undefined at one scope just
  # means "defer to the next scope". Fail only if the resolved effective policy
  # would block our scripts.
  $effective = Get-ExecutionPolicy
  $allowed = @('RemoteSigned', 'Unrestricted', 'Bypass')
  if ($effective -in $allowed) { return $true }
  Write-Host ""
  Write-Host "PowerShell effective execution policy is '$effective'." -ForegroundColor Red
  Write-Host "These scripts require RemoteSigned (or less restrictive). Run this once:" -ForegroundColor Yellow
  Write-Host ""
  Write-Host "    Set-ExecutionPolicy -Scope CurrentUser RemoteSigned" -ForegroundColor White
  Write-Host ""
  Write-Host "Then re-run this script." -ForegroundColor Yellow
  return $false
}

function Test-AutoEmailPSVersion {
  param([Version]$Minimum = '7.0')
  if ($PSVersionTable.PSVersion -ge $Minimum) { return $true }
  Write-Host ""
  Write-Host "PowerShell $($PSVersionTable.PSVersion) detected. These scripts require PowerShell $Minimum or newer." -ForegroundColor Red
  Write-Host "Install from: https://aka.ms/powershell" -ForegroundColor Yellow
  Write-Host "Then re-run this script from 'pwsh', not 'powershell'." -ForegroundColor Yellow
  return $false
}

function Confirm-AutoEmailAction {
  param(
    [Parameter(Mandatory)][string]$Prompt,
    [switch]$DefaultYes
  )
  if ($script:AutoEmailNonInteractive) {
    return [bool]$DefaultYes
  }
  $suffix = if ($DefaultYes) { "[Y/n]" } else { "[y/N]" }
  $response = Read-Host "$Prompt $suffix"
  if ([string]::IsNullOrWhiteSpace($response)) {
    return [bool]$DefaultYes
  }
  return $response -match '^[Yy]'
}

function Install-AutoEmailModule {
  param(
    [Parameter(Mandatory)][string]$Name,
    [string]$MinimumVersion,
    [switch]$NonInteractive
  )

  $existing = Get-Module -ListAvailable -Name $Name | Sort-Object Version -Descending | Select-Object -First 1
  if ($existing) {
    if ($MinimumVersion -and ($existing.Version -lt [Version]$MinimumVersion)) {
      Write-AutoEmailWarn "Module '$Name' is installed at $($existing.Version) but $MinimumVersion+ is required."
    } else {
      Write-AutoEmailSkip "Module '$Name' $($existing.Version) installed"
      return $true
    }
  } else {
    Write-Host "  [?] Required module '$Name' is not installed." -ForegroundColor Yellow
  }

  $consent = $NonInteractive -or (Confirm-AutoEmailAction -Prompt "      Install '$Name' now for your user (no admin needed)?" -DefaultYes)
  if (-not $consent) {
    Write-AutoEmailFail "Cannot continue without module '$Name'." -FallbackSection "Prerequisites (install manually with: Install-Module $Name -Scope CurrentUser)"
    return $false
  }

  try {
    $params = @{ Name = $Name; Scope = 'CurrentUser'; Force = $true; AllowClobber = $true; ErrorAction = 'Stop' }
    if ($MinimumVersion) { $params['MinimumVersion'] = $MinimumVersion }
    Install-Module @params
    Write-AutoEmailStep "Installed module '$Name'"
    return $true
  } catch {
    Write-AutoEmailFail "Could not install '$Name': $($_.Exception.Message)" -FallbackSection "Prerequisites"
    return $false
  }
}

function Test-AutoEmailPacCli {
  $pac = Get-Command pac -ErrorAction SilentlyContinue
  if ($pac) {
    Write-AutoEmailSkip "Power Platform CLI (pac) found at $($pac.Source)"
    return $true
  }
  Write-AutoEmailWarn "Power Platform CLI (pac) not found. Required for tools/import-flows.ps1 (Phase 6)."
  Write-Host "      Install with: winget install Microsoft.PowerPlatformCLI" -ForegroundColor Yellow
  Write-Host "      Or download:  https://aka.ms/PowerPlatformCLI" -ForegroundColor Yellow
  Write-Host "      (Not needed if you build flows manually using SETUP.md sections 9-12.)" -ForegroundColor DarkGray
  return $false
}

function Test-AutoEmailInternet {
  try {
    $r = Invoke-WebRequest -Uri "https://graph.microsoft.com/v1.0/`$metadata" -UseBasicParsing -TimeoutSec 10 -ErrorAction Stop
    Write-AutoEmailSkip "Reachable: graph.microsoft.com (HTTP $($r.StatusCode))"
    return $true
  } catch {
    Write-AutoEmailFail "Cannot reach graph.microsoft.com: $($_.Exception.Message)" -FallbackSection "(check your network/VPN and try again)"
    return $false
  }
}

function Read-AutoEmailValidatedInput {
  param(
    [Parameter(Mandatory)][string]$Prompt,
    [string]$Example,
    [string]$ValidationRegex,
    [string]$ValidationDescription,
    [switch]$AllowBlank
  )
  while ($true) {
    $hint = if ($Example) { " (e.g., $Example)" } else { "" }
    $value = Read-Host "$Prompt$hint"
    if ([string]::IsNullOrWhiteSpace($value)) {
      if ($AllowBlank) { return "" }
      Write-Host "      Value is required." -ForegroundColor Yellow
      continue
    }
    if ($ValidationRegex -and ($value -notmatch $ValidationRegex)) {
      Write-Host "      Invalid: $ValidationDescription" -ForegroundColor Yellow
      continue
    }
    return $value.Trim()
  }
}

function Test-AutoEmailBroadSharePointPrincipal {
  param(
    [string]$Title,
    [string]$LoginName
  )

  $combined = "$Title $LoginName".Trim()
  if ([string]::IsNullOrWhiteSpace($combined)) { return $false }

  $broadPrincipalPatterns = @(
    '(?i)\beveryone except external users\b',
    '(?i)^everyone$',
    '(?i)\beveryone\b',
    '(?i)spo-grid-all-users'
  )

  foreach ($pattern in $broadPrincipalPatterns) {
    if ($combined -match $pattern) { return $true }
  }
  return $false
}

function Get-AutoEmailBroadSharePointAccess {
  $findings = New-Object System.Collections.Generic.List[object]

  try {
    $web = Get-PnPWeb -Includes RoleAssignments -ErrorAction Stop
    foreach ($assignment in @($web.RoleAssignments)) {
      try {
        Get-PnPProperty -ClientObject $assignment -Property Member, RoleDefinitionBindings -ErrorAction Stop | Out-Null
      } catch {
        continue
      }

      $member = $assignment.Member
      if ($member -and (Test-AutoEmailBroadSharePointPrincipal -Title $member.Title -LoginName $member.LoginName)) {
        $roles = @($assignment.RoleDefinitionBindings | ForEach-Object { $_.Name }) -join ', '
        $findings.Add([pscustomobject]@{
          Kind      = 'WebPermission'
          Container = 'site'
          Title     = $member.Title
          LoginName = $member.LoginName
          Roles     = $roles
        }) | Out-Null
      }
    }
  } catch {
    Write-AutoEmailWarn "Could not inspect direct SharePoint site permissions: $($_.Exception.Message)"
  }

  try {
    foreach ($group in @(Get-PnPGroup -ErrorAction Stop)) {
      try {
        $members = Get-PnPGroupMember -Group $group -ErrorAction Stop
      } catch {
        Write-AutoEmailWarn "Could not inspect SharePoint group '$($group.Title)': $($_.Exception.Message)"
        continue
      }

      foreach ($member in @($members)) {
        if (Test-AutoEmailBroadSharePointPrincipal -Title $member.Title -LoginName $member.LoginName) {
          $findings.Add([pscustomobject]@{
            Kind      = 'GroupMember'
            Container = $group.Title
            Title     = $member.Title
            LoginName = $member.LoginName
            Roles     = 'via SharePoint group'
          }) | Out-Null
        }
      }
    }
  } catch {
    Write-AutoEmailWarn "Could not inspect SharePoint group membership: $($_.Exception.Message)"
  }

  return @($findings)
}
