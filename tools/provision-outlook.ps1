#requires -Version 7.0
<#
.SYNOPSIS
  Provisions Outlook mail folders and master categories for auto-email.

.DESCRIPTION
  Replaces SETUP.md sections 8 (Flow -1: Outlook Setup) when scripting succeeds.
  Idempotent: existing folders/categories are detected and skipped.

  Creates under Inbox: Read Later, Drafts to Finish, Needs My Judgment, Digest,
  Auto-Junk. Creates master categories for AI: reply-needed, AI: read-only,
  AI: follow-up-needs-fact, AI: follow-up-sensitive, AI: digest, AI: auto-junk,
  AI: opt-out, AI: needs-verify.

  Captures the 5 folder IDs into tools/provision-state.json so import-flows.ps1
  can bind Power Automate environment variables to them.

.PARAMETER NonInteractive
  Don't prompt for module installs (assume yes). Used by setup.ps1.

.PARAMETER TenantId
  Optional Entra tenant id to scope the Graph login. Useful for multi-tenant
  accounts.
#>
param(
  [switch]$NonInteractive,
  [string]$TenantId
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot "_lib.ps1")

if ($NonInteractive) { Set-AutoEmailNonInteractive $true }

$manifest = Get-AutoEmailManifest

Write-AutoEmailHeader "auto-email Outlook provisioning"

# 1. Modules
$mods = @('Microsoft.Graph.Authentication', 'Microsoft.Graph.Users', 'Microsoft.Graph.Mail')
foreach ($m in $mods) {
  if (-not (Install-AutoEmailModule -Name $m -MinimumVersion '2.0.0' -NonInteractive:$NonInteractive)) { exit 1 }
}
foreach ($m in $mods) { Import-Module $m -ErrorAction Stop }

# 2. Connect
$scopes = @('Mail.ReadWrite', 'MailboxSettings.ReadWrite')
Write-Host ""
Write-Host "Signing in to Microsoft Graph (a browser window will open)..." -ForegroundColor White
try {
  $connectParams = @{ Scopes = $scopes; NoWelcome = $true }
  if ($TenantId) { $connectParams['TenantId'] = $TenantId }
  Connect-MgGraph @connectParams | Out-Null
} catch {
  Write-AutoEmailFail "Graph sign-in failed: $($_.Exception.Message)" -FallbackSection "Section 8 (Flow -1: Outlook Setup)"
  exit 1
}

$ctx = Get-MgContext
if (-not $ctx) {
  Write-AutoEmailFail "Graph context unavailable after sign-in." -FallbackSection "Section 8"
  exit 1
}
$me = $ctx.Account
Write-AutoEmailStep "Signed in as $me"
foreach ($s in $scopes) {
  if ($ctx.Scopes -notcontains $s) {
    Write-AutoEmailWarn "Granted scopes do not include '$s'. Some operations may fail."
  }
}

try {
  # 3. Folders
  Write-Host ""
  Write-Host "Provisioning Inbox subfolders..." -ForegroundColor White

  try {
    $existing = Get-MgUserMailFolderChildFolder -UserId $me -MailFolderId 'inbox' -All -ErrorAction Stop
  } catch {
    Write-AutoEmailFail "Could not list Inbox subfolders: $($_.Exception.Message)" -FallbackSection "Section 8"
    exit 1
  }

  $folderIds = @{}
  foreach ($f in $manifest.dayOne.folders) {
    $match = $existing | Where-Object DisplayName -eq $f.name | Select-Object -First 1
    if ($match) {
      Write-AutoEmailSkip "Folder '$($f.name)'"
      $folderIds[$f.environmentVariable] = $match.Id
      continue
    }
    try {
      $created = New-MgUserMailFolderChildFolder -UserId $me -MailFolderId 'inbox' `
        -BodyParameter @{ displayName = $f.name } -ErrorAction Stop
      $folderIds[$f.environmentVariable] = $created.Id
      Write-AutoEmailStep "Created folder '$($f.name)'"
    } catch {
      Write-AutoEmailFail "Could not create folder '$($f.name)': $($_.Exception.Message)" -FallbackSection "Section 8 (Inbox subfolders list)"
      exit 1
    }
  }

  # 4. Categories
  Write-Host ""
  Write-Host "Provisioning Outlook master categories..." -ForegroundColor White

  try {
    $existingCats = Get-MgUserOutlookMasterCategory -UserId $me -All -ErrorAction Stop
  } catch {
    Write-AutoEmailFail "Could not list master categories: $($_.Exception.Message)" -FallbackSection "Section 8 (Outlook categories list)"
    exit 1
  }

  $allCats = @() + $manifest.dayOne.categories + $manifest.dayOne.extraCategories
  foreach ($c in $allCats) {
    $match = $existingCats | Where-Object DisplayName -eq $c.outlookCategory | Select-Object -First 1
    if ($match) {
      if ($match.Color -ne $c.graphPreset) {
        try {
          Update-MgUserOutlookMasterCategory -UserId $me -OutlookCategoryId $match.Id `
            -BodyParameter @{ color = $c.graphPreset } -ErrorAction Stop | Out-Null
          Write-AutoEmailStep "Updated category '$($c.outlookCategory)' color from $($match.Color) to $($c.graphPreset)"
        } catch {
          Write-AutoEmailFail "Could not update category '$($c.outlookCategory)' color from $($match.Color) to $($c.graphPreset): $($_.Exception.Message)" -FallbackSection "Section 8 (Outlook categories list)"
          exit 1
        }
      } else {
        Write-AutoEmailSkip "Category '$($c.outlookCategory)' ($($match.Color))"
      }
      continue
    }
    try {
      New-MgUserOutlookMasterCategory -UserId $me `
        -BodyParameter @{ displayName = $c.outlookCategory; color = $c.graphPreset } -ErrorAction Stop | Out-Null
      Write-AutoEmailStep "Created category '$($c.outlookCategory)' = $($c.color) ($($c.graphPreset))"
    } catch {
      Write-AutoEmailFail "Could not create category '$($c.outlookCategory)': $($_.Exception.Message)" -FallbackSection "Section 8 (Outlook categories list)"
      exit 1
    }
  }

  # 5. Persist folder IDs for the flow-import script and print them for manual paste.
  Set-AutoEmailStateValue -Path "outlook.folderIds" -Value $folderIds
  Set-AutoEmailStateValue -Path "outlook.userPrincipalName" -Value $me

  Write-Host ""
  Write-Host "Folder IDs captured (also written to tools/provision-state.json):" -ForegroundColor Cyan
  foreach ($k in $folderIds.Keys | Sort-Object) {
    Write-Host ("  {0,-28} = {1}" -f $k, $folderIds[$k]) -ForegroundColor White
  }
  Write-Host ""
  Write-Host "If you build flows manually, paste these into Power Automate environment variables." -ForegroundColor DarkGray

  Set-AutoEmailPhaseDone "provision-outlook"
  Write-Host ""
  Write-Host "Outlook provisioning complete. Next: .\tools\validate-tenant.ps1" -ForegroundColor Green
}
finally {
  try { Disconnect-MgGraph -ErrorAction SilentlyContinue | Out-Null } catch { }
}
