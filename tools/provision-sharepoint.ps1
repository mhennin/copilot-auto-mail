#requires -Version 7.0
<#
.SYNOPSIS
  Provisions the auto-email SharePoint site, Knowledge library, and the 5 day-one lists.

.DESCRIPTION
  Replaces SETUP.md sections 1 (Private SharePoint Site) and 5 (SharePoint Lists)
  when scripting succeeds. Idempotent: existing site/library/lists/columns are
  detected and skipped.

  Schema is read entirely from tools/setup-manifest.json so this script and
  SETUP.md cannot drift.

.PARAMETER TenantUrl
  Root SharePoint URL like https://contoso.sharepoint.com. Required on first run;
  cached in tools/provision-state.json after that.

.PARAMETER SiteAlias
  Alias for the team site (used for the URL). Defaults to "auto-email".

.PARAMETER ClientId
  Entra app (client) ID for PnP delegated auth. One-time tenant setup:
    Register-PnPEntraIDAppForInteractiveLogin -ApplicationName 'AutoEmailPnP' -Tenant <tenant>.onmicrosoft.com -Interactive
  Cached after first run.

.PARAMETER SkipUpload
  Skip uploading auto-email/ contents (useful when re-running after a partial
  failure during list creation only).

.PARAMETER ForceUpload
  Overwrite files already present in the SharePoint Knowledge library. By
  default, existing files are skipped so reruns do not clobber learned or
  manually edited knowledge.

.PARAMETER NonInteractive
  Don't prompt for module installs (assume yes). Used by setup.ps1.
#>
param(
  [string]$TenantUrl,
  [string]$SiteAlias = 'auto-email',
  [string]$ClientId,
  [switch]$SkipUpload,
  [switch]$ForceUpload,
  [switch]$NonInteractive
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot "_lib.ps1")

if ($NonInteractive) { Set-AutoEmailNonInteractive $true }

$manifest = Get-AutoEmailManifest

Write-AutoEmailHeader "auto-email SharePoint provisioning"

# 1. Module
if (-not (Install-AutoEmailModule -Name 'PnP.PowerShell' -MinimumVersion '2.4.0' -NonInteractive:$NonInteractive)) {
  exit 1
}
Import-Module PnP.PowerShell -ErrorAction Stop

# 2. Resolve inputs (TenantUrl, ClientId), cached in state.
$cachedTenantUrl = Get-AutoEmailStateValue "sharepoint.tenantUrl"
$cachedClientId  = Get-AutoEmailStateValue "sharepoint.pnpClientId"

if (-not $TenantUrl) { $TenantUrl = $cachedTenantUrl }
if (-not $TenantUrl) {
  $TenantUrl = Read-AutoEmailValidatedInput `
    -Prompt "SharePoint tenant root URL" `
    -Example "https://contoso.sharepoint.com" `
    -ValidationRegex '^https://[a-z0-9\-]+\.sharepoint\.com/?$' `
    -ValidationDescription "Like https://contoso.sharepoint.com"
}
$TenantUrl = $TenantUrl.TrimEnd('/')
Set-AutoEmailStateValue -Path "sharepoint.tenantUrl" -Value $TenantUrl

if (-not $ClientId) { $ClientId = $cachedClientId }
if (-not $ClientId) {
  Write-Host ""
  Write-Host "PnP.PowerShell 2.x requires a registered Entra app for delegated sign-in." -ForegroundColor Yellow
  Write-Host "One-time setup (run in a separate elevated pwsh session, requires Global Admin):" -ForegroundColor Yellow
  Write-Host ""
  Write-Host "    Register-PnPEntraIDAppForInteractiveLogin -ApplicationName 'AutoEmailPnP' ``" -ForegroundColor White
  Write-Host "      -Tenant <yourtenant>.onmicrosoft.com -Interactive" -ForegroundColor White
  Write-Host ""
  Write-Host "Copy the printed Client (Application) ID and paste it here." -ForegroundColor Yellow
  $ClientId = Read-AutoEmailValidatedInput `
    -Prompt "PnP Entra app Client ID" `
    -Example "11111111-2222-3333-4444-555555555555" `
    -ValidationRegex '^[0-9a-fA-F\-]{36}$' `
    -ValidationDescription "GUID format"
}
Set-AutoEmailStateValue -Path "sharepoint.pnpClientId" -Value $ClientId

$siteUrl = "$TenantUrl/sites/$SiteAlias"
$adminUrl = $TenantUrl -replace '\.sharepoint\.com$', '-admin.sharepoint.com'
Set-AutoEmailStateValue -Path "sharepoint.siteUrl" -Value $siteUrl

# 3. Connect helper — Get-PnPTenantSite and New-PnPSite require an admin-site
# connection. After provisioning we reconnect to the site URL for list/file ops.
function Connect-AutoEmailPnP {
  param([Parameter(Mandatory)][string]$Url)
  try {
    Connect-PnPOnline -Url $Url -Interactive -ClientId $ClientId -ErrorAction Stop
    return $true
  } catch {
    Write-AutoEmailFail "PnP sign-in failed for $Url`: $($_.Exception.Message)" -FallbackSection "Section 1 (Create the Private SharePoint Site)"
    return $false
  }
}

Write-Host ""
Write-Host "Connecting to SharePoint admin ($adminUrl)..." -ForegroundColor White
if (-not (Connect-AutoEmailPnP -Url $adminUrl)) { exit 1 }
Write-AutoEmailStep "Connected to $adminUrl"

try {
  # 4. Site (create or reuse)
  $siteExists = $false
  try {
    $siteInfo = Get-PnPTenantSite -Url $siteUrl -ErrorAction Stop
    if ($siteInfo) {
      Write-AutoEmailSkip "Site '$($manifest.dayOne.siteName)' already exists at $siteUrl"
      $siteExists = $true
    }
  } catch {
    # Get-PnPTenantSite throws on 404 — that's the expected "site doesn't exist" path.
    $siteExists = $false
  }

  if (-not $siteExists) {
    try {
      # PnP.PowerShell 2.x interactive auth stores no PSCredential, so we always
      # prompt for the owning UPN here (no safe default).
      $owner = Read-AutoEmailValidatedInput `
        -Prompt "Your UPN (site owner)" `
        -Example "jdoe@contoso.com" `
        -ValidationRegex "^[^@\s]+@[^@\s]+\.[^@\s]+$" `
        -ValidationDescription "Email address"
      New-PnPSite -Type TeamSiteWithoutMicrosoft365Group `
        -Title $manifest.dayOne.siteName `
        -Url $siteUrl `
        -Owner $owner `
        -ErrorAction Stop | Out-Null
      Write-AutoEmailStep "Created site '$($manifest.dayOne.siteName)' at $siteUrl"
      Write-AutoEmailWarn "Confirm site privacy is 'Private' and remove any broad groups (SETUP.md section 1, step 4)."
    } catch {
      Write-AutoEmailFail "Could not create site: $($_.Exception.Message)" -FallbackSection "Section 1 (Create the Private SharePoint Site)"
      exit 1
    }
  }
}
finally {
  # Always close the admin connection before reconnecting to the site, so we
  # don't accidentally run list/file cmdlets against the admin context.
  try { Disconnect-PnPOnline -ErrorAction SilentlyContinue } catch { }
}

Write-Host ""
Write-Host "Connecting to site $siteUrl..." -ForegroundColor White
if (-not (Connect-AutoEmailPnP -Url $siteUrl)) { exit 1 }
Write-AutoEmailStep "Connected to site"

try {

# 5. Knowledge library
$lib = $manifest.dayOne.documentLibrary
try {
  $existingLib = Get-PnPList -Identity $lib -ErrorAction SilentlyContinue
} catch {
  $existingLib = $null
}
if ($existingLib) {
  Write-AutoEmailSkip "Document library '$lib'"
} else {
  try {
    New-PnPList -Title $lib -Template DocumentLibrary -ErrorAction Stop | Out-Null
    Write-AutoEmailStep "Created document library '$lib'"
  } catch {
    Write-AutoEmailFail "Could not create library '$lib': $($_.Exception.Message)" -FallbackSection "Section 1 (Create a document library named Knowledge)"
    exit 1
  }
}

# 6. Upload auto-email/ contents
if (-not $SkipUpload) {
  Write-Host ""
  Write-Host "Uploading $($manifest.dayOne.documentLibrarySourcePath)/ contents..." -ForegroundColor White
  $srcRoot = Join-Path (Get-AutoEmailRoot) $manifest.dayOne.documentLibrarySourcePath
  if (-not (Test-Path -LiteralPath $srcRoot)) {
    Write-AutoEmailFail "Source folder $srcRoot not found." -FallbackSection "Section 1 (Upload the auto-email/ folder)"
    exit 1
  }

  $uploaded = 0
  $overwrittenCount = 0
  $skippedCount = 0
  $failedUploads = 0
  Get-ChildItem -LiteralPath $srcRoot -Recurse -File |
    Where-Object { $_.Name -ne '.gitkeep' } |
    ForEach-Object {
    $file = $_
    $relative = $file.FullName.Substring($srcRoot.Length + 1).Replace('\', '/')
    $relativeDir = Split-Path -Path $relative -Parent
    $serverFolder = if ($relativeDir) { "$lib/$($relativeDir.Replace('\','/'))" } else { $lib }
    $serverFile = "$serverFolder/$($file.Name)"
    try {
      Resolve-PnPFolder -SiteRelativePath $serverFolder -ErrorAction Stop | Out-Null
      $existingFile = Get-PnPFile -Url $serverFile -AsListItem -ErrorAction SilentlyContinue
      if ($existingFile -and -not $ForceUpload) {
        $skippedCount++
      } else {
        Add-PnPFile -Path $file.FullName -Folder $serverFolder -ErrorAction Stop | Out-Null
        if ($existingFile) {
          $overwrittenCount++
        } else {
          $uploaded++
        }
      }
    } catch {
      Write-AutoEmailWarn "Skipped $relative`: $($_.Exception.Message)"
      $failedUploads++
    }
  }
  if ($failedUploads -gt 0) {
    Write-AutoEmailFail "$failedUploads Knowledge file upload(s) failed. Re-run after resolving the warnings above." -FallbackSection "Section 1 (Upload the auto-email/ folder)"
    exit 1
  }
  Write-AutoEmailStep "Uploaded $uploaded new file(s); $skippedCount existing/skipped; $overwrittenCount overwritten"
} else {
  Write-AutoEmailSkip "Knowledge upload (SkipUpload)"
}

# The site type created here is not group-connected, but tenants can still add
# broad principals through site permissions or SharePoint groups. Detect them so
# validation can enforce the SETUP.md privacy requirement.
$broadAccess = Get-AutoEmailBroadSharePointAccess
if ($broadAccess.Count -gt 0) {
  Write-AutoEmailWarn "Broad SharePoint access detected. Remove these principals before go-live:"
  foreach ($entry in $broadAccess) {
    Write-Host "      $($entry.Kind) '$($entry.Container)': $($entry.Title) [$($entry.LoginName)] ($($entry.Roles))" -ForegroundColor Yellow
  }
} else {
  Write-AutoEmailStep "No broad SharePoint principals detected"
}

# 7. Lists
Write-Host ""
Write-Host "Provisioning SharePoint lists..." -ForegroundColor White

$listIds = @{}

function Get-AutoEmailPnpFieldType {
  param([Parameter(Mandatory)][string]$ManifestType)

  switch ($ManifestType) {
    'Text'     { 'Text' }
    'Note'     { 'Note' }
    'DateTime' { 'DateTime' }
    'Boolean'  { 'Boolean' }
    'Number'   { 'Number' }
    'URL'      { 'URL' }
    'Choice'   { 'Choice' }
    default    { throw "Unknown column type '$ManifestType'" }
  }
}

function Set-AutoEmailFieldSettings {
  param(
    [Parameter(Mandatory)][string]$ListName,
    [Parameter(Mandatory)]$Column,
    [Parameter(Mandatory)][string]$PnpType
  )

  $values = @{}
  if ($Column.PSObject.Properties.Match('default').Count) {
    $values['DefaultValue'] = switch ($PnpType) {
      'Boolean' { if ($Column.default) { '1' } else { '0' } }
      default   { [string]$Column.default }
    }
  }
  if ($PnpType -eq 'Number') {
    if ($Column.PSObject.Properties.Match('decimals').Count) { $values['Decimals'] = [int]$Column.decimals }
    if ($Column.PSObject.Properties.Match('min').Count) { $values['MinimumValue'] = [double]$Column.min }
    if ($Column.PSObject.Properties.Match('max').Count) { $values['MaximumValue'] = [double]$Column.max }
  }

  if ($values.Count -eq 0) { return }

  try {
    Set-PnPField -List $ListName -Identity $Column.name -Values $values -ErrorAction Stop | Out-Null
    Write-AutoEmailStep "  field '$($Column.name)' settings"
  } catch {
    Write-AutoEmailWarn "    Field settings for '$($Column.name)' could not be set: $($_.Exception.Message)"
  }
}

foreach ($listDef in $manifest.dayOne.lists) {
  $listName = $listDef.name
  $existing = $null
  try { $existing = Get-PnPList -Identity $listName -ErrorAction SilentlyContinue } catch { }

  if ($existing) {
    Write-AutoEmailSkip "List '$listName'"
    $listIds[$listName] = $existing.Id.Guid
  } else {
    try {
      New-PnPList -Title $listName -Template GenericList -ErrorAction Stop | Out-Null
      $existing = Get-PnPList -Identity $listName -ErrorAction Stop
      $listIds[$listName] = $existing.Id.Guid
      Write-AutoEmailStep "Created list '$listName'"
    } catch {
      Write-AutoEmailFail "Could not create list '$listName': $($_.Exception.Message)" -FallbackSection "Section 5.$($manifest.dayOne.lists.IndexOf($listDef) + 1) ($listName)"
      exit 1
    }
  }

  # Columns
  $existingFields = Get-PnPField -List $listName | Where-Object { -not $_.FromBaseType -and -not $_.Hidden }
  $existingNames = @($existingFields | ForEach-Object { $_.InternalName })

  foreach ($col in $listDef.columns) {
    $pnpType = Get-AutoEmailPnpFieldType -ManifestType $col.type

    if ($existingNames -contains $col.name -or $col.name -eq 'Title') {
      Write-AutoEmailSkip "  field '$($col.name)'"
      if ($col.name -ne 'Title') {
        Set-AutoEmailFieldSettings -ListName $listName -Column $col -PnpType $pnpType
      }
      continue
    }

    try {
      $params = @{
        List         = $listName
        DisplayName  = $col.name
        InternalName = $col.name
        Type         = $pnpType
        ErrorAction  = 'Stop'
      }
      if ($pnpType -eq 'Choice' -and $col.PSObject.Properties.Match('choices').Count) {
        $params['Choices'] = @($col.choices)
      }
      Add-PnPField @params | Out-Null
      Write-AutoEmailStep "  field '$($col.name)' ($pnpType)"
    } catch {
      Write-AutoEmailFail "  Could not add field '$($col.name)' to '$listName': $($_.Exception.Message)" -FallbackSection "Section 5.$($manifest.dayOne.lists.IndexOf($listDef) + 1) ($listName)"
      exit 1
    }

    Set-AutoEmailFieldSettings -ListName $listName -Column $col -PnpType $pnpType
  }
}

# 8. Persist
Set-AutoEmailStateValue -Path "sharepoint.listIds" -Value $listIds
Set-AutoEmailStateValue -Path "sharepoint.documentLibrary" -Value $lib

Write-Host ""
Write-Host "SharePoint list IDs (written to tools/provision-state.json):" -ForegroundColor Cyan
foreach ($k in $listIds.Keys | Sort-Object) {
  Write-Host ("  {0,-20} = {1}" -f $k, $listIds[$k]) -ForegroundColor White
}

Set-AutoEmailPhaseDone "provision-sharepoint"
Write-Host ""
Write-Host "SharePoint provisioning complete. Next: .\tools\provision-outlook.ps1 (if not already done) or .\tools\validate-tenant.ps1" -ForegroundColor Green

}
finally {
  try { Disconnect-PnPOnline -ErrorAction SilentlyContinue } catch { }
}
