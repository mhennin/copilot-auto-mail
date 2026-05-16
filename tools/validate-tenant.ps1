#requires -Version 7.0
<#
.SYNOPSIS
  Post-provisioning check: confirms every tenant artifact described in the
  manifest actually exists.

.DESCRIPTION
  Connects to Graph and SharePoint using the IDs cached in provision-state.json
  and verifies:
    - all 5 Inbox subfolders exist
    - all 6 + 2 Outlook master categories exist with the expected color preset
    - SharePoint site reachable
    - Knowledge document library exists
    - all 5 SharePoint lists exist with every expected column

  Exit code 0 = green; 1 = something missing.

.PARAMETER NonInteractive
  Don't prompt for module installs (assume yes).
#>
param(
  [switch]$NonInteractive
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot "_lib.ps1")

if ($NonInteractive) { Set-AutoEmailNonInteractive $true }

$manifest = Get-AutoEmailManifest

Write-AutoEmailHeader "auto-email tenant validation"

$failures = 0
function Write-AutoEmailValidationFail([string]$msg) {
  Write-Host "  [X] $msg" -ForegroundColor Red
  $script:failures++
}
function Write-AutoEmailValidationOk([string]$msg) {
  Write-Host "  [+] $msg" -ForegroundColor Green
}

function Get-AutoEmailPSObjectProperty {
  param($Object, [Parameter(Mandatory)][string]$Name)
  if ($null -eq $Object) { return $null }
  if ($Object.PSObject.Properties.Match($Name).Count) { return $Object.$Name }
  return $null
}

function Get-AutoEmailExpectedPnpFieldType {
  param([Parameter(Mandatory)][string]$ManifestType)

  switch ($ManifestType) {
    'Text'     { 'Text' }
    'Note'     { 'Note' }
    'DateTime' { 'DateTime' }
    'Boolean'  { 'Boolean' }
    'Number'   { 'Number' }
    'URL'      { 'URL' }
    'Choice'   { 'Choice' }
    default    { $ManifestType }
  }
}

# ---- Outlook ----
Write-Host ""
Write-Host "Outlook artifacts..." -ForegroundColor White

$expectedFolderIds = Get-AutoEmailStateValue "outlook.folderIds"
if (-not $expectedFolderIds) {
  Write-AutoEmailValidationFail "tools/provision-state.json has no outlook.folderIds. Run provision-outlook.ps1 first."
} else {
  foreach ($mod in @('Microsoft.Graph.Authentication','Microsoft.Graph.Users','Microsoft.Graph.Mail')) {
    if (-not (Install-AutoEmailModule -Name $mod -MinimumVersion '2.0.0' -NonInteractive:$NonInteractive)) { exit 1 }
    Import-Module $mod -ErrorAction Stop
  }

  try {
    Connect-MgGraph -Scopes 'Mail.Read','MailboxSettings.Read' -NoWelcome | Out-Null
    $me = (Get-MgContext).Account

    $folders = Get-MgUserMailFolderChildFolder -UserId $me -MailFolderId 'inbox' -All
    foreach ($f in $manifest.dayOne.folders) {
      $match = $folders | Where-Object DisplayName -eq $f.name | Select-Object -First 1
      $expectedId = Get-AutoEmailPSObjectProperty -Object $expectedFolderIds -Name $f.environmentVariable
      if (-not $match) {
        Write-AutoEmailValidationFail "Inbox subfolder '$($f.name)' not found"
      } elseif ($expectedId -and $expectedId -ne $match.Id) {
        Write-AutoEmailValidationFail "Folder '$($f.name)' id drift: state says $expectedId, tenant says $($match.Id)"
      } else {
        Write-AutoEmailValidationOk "Folder '$($f.name)' ($($match.Id))"
      }
    }

    $cats = Get-MgUserOutlookMasterCategory -UserId $me -All
    $allCats = @() + $manifest.dayOne.categories + $manifest.dayOne.extraCategories
    foreach ($c in $allCats) {
      $match = $cats | Where-Object DisplayName -eq $c.outlookCategory | Select-Object -First 1
      if (-not $match) {
        Write-AutoEmailValidationFail "Category '$($c.outlookCategory)' not found"
      } elseif ($match.Color -ne $c.graphPreset) {
        Write-AutoEmailValidationFail "Category '$($c.outlookCategory)' has color $($match.Color); expected $($c.graphPreset) ($($c.color))"
      } else {
        Write-AutoEmailValidationOk "Category '$($c.outlookCategory)' = $($match.Color)"
      }
    }

  } catch {
    Write-AutoEmailValidationFail "Graph check error: $($_.Exception.Message)"
  } finally {
    try { Disconnect-MgGraph -ErrorAction SilentlyContinue | Out-Null } catch { }
  }
}

# ---- SharePoint ----
Write-Host ""
Write-Host "SharePoint artifacts..." -ForegroundColor White

$siteUrl = Get-AutoEmailStateValue "sharepoint.siteUrl"
$clientId = Get-AutoEmailStateValue "sharepoint.pnpClientId"
if (-not $siteUrl -or -not $clientId) {
  Write-AutoEmailValidationFail "tools/provision-state.json missing sharepoint.siteUrl or pnpClientId. Run provision-sharepoint.ps1 first."
} else {
  if (-not (Install-AutoEmailModule -Name 'PnP.PowerShell' -MinimumVersion '2.4.0' -NonInteractive:$NonInteractive)) { exit 1 }
  Import-Module PnP.PowerShell -ErrorAction Stop

  try {
    Connect-PnPOnline -Url $siteUrl -Interactive -ClientId $clientId -ErrorAction Stop | Out-Null
    Write-AutoEmailValidationOk "Connected to $siteUrl"

    $broadAccess = Get-AutoEmailBroadSharePointAccess
    if ($broadAccess.Count -gt 0) {
      foreach ($entry in $broadAccess) {
        Write-AutoEmailValidationFail "Broad SharePoint access detected: $($entry.Kind) '$($entry.Container)' includes '$($entry.Title)' ($($entry.LoginName))"
      }
    } else {
      Write-AutoEmailValidationOk "No broad SharePoint principals detected"
    }

    $lib = $manifest.dayOne.documentLibrary
    $libObj = Get-PnPList -Identity $lib -ErrorAction SilentlyContinue
    if ($libObj) {
      Write-AutoEmailValidationOk "Document library '$lib'"

      $srcRoot = Join-Path (Get-AutoEmailRoot) $manifest.dayOne.documentLibrarySourcePath
      if (-not (Test-Path -LiteralPath $srcRoot)) {
        Write-AutoEmailValidationFail "Local Knowledge source folder '$srcRoot' missing; cannot validate uploaded KB files"
      } else {
        $checkedFiles = 0
        $missingFiles = 0
        Get-ChildItem -LiteralPath $srcRoot -Recurse -File |
          Where-Object { $_.Name -ne '.gitkeep' } |
          ForEach-Object {
            $relative = $_.FullName.Substring($srcRoot.Length + 1).Replace('\', '/')
            $serverFile = "$lib/$relative"
            $checkedFiles++
            $remoteFile = Get-PnPFile -Url $serverFile -AsListItem -ErrorAction SilentlyContinue
            if (-not $remoteFile) {
              $missingFiles++
              Write-AutoEmailValidationFail "Knowledge file missing from SharePoint: $serverFile"
            }
          }
        if ($missingFiles -eq 0) {
          Write-AutoEmailValidationOk "Knowledge files uploaded ($checkedFiles checked)"
        }
      }
    } else {
      Write-AutoEmailValidationFail "Document library '$lib' missing"
    }

    foreach ($listDef in $manifest.dayOne.lists) {
      $list = Get-PnPList -Identity $listDef.name -ErrorAction SilentlyContinue
      if (-not $list) {
        Write-AutoEmailValidationFail "List '$($listDef.name)' missing"
        continue
      }
      Write-AutoEmailValidationOk "List '$($listDef.name)'"
      $fields = Get-PnPField -List $listDef.name
      foreach ($col in $listDef.columns) {
        if ($col.name -eq 'Title') { continue }
        $field = $fields | Where-Object InternalName -eq $col.name | Select-Object -First 1
        if (-not $field) {
          Write-AutoEmailValidationFail "  Field '$($col.name)' missing on list '$($listDef.name)'"
          continue
        }

        $expectedType = Get-AutoEmailExpectedPnpFieldType -ManifestType $col.type
        if ($field.TypeAsString -ne $expectedType) {
          Write-AutoEmailValidationFail "  Field '$($col.name)' on list '$($listDef.name)' has type '$($field.TypeAsString)', expected '$expectedType'"
          continue
        }

        if ($col.type -eq 'Choice' -and $col.PSObject.Properties.Match('choices').Count) {
          $actualChoices = @($field.Choices)
          $missingChoices = @($col.choices | Where-Object { $actualChoices -notcontains $_ })
          if ($missingChoices.Count -gt 0) {
            Write-AutoEmailValidationFail "  Field '$($col.name)' on list '$($listDef.name)' is missing choice(s): $($missingChoices -join ', ')"
            continue
          }
        }

        if ($col.type -eq 'Number') {
          if ($col.PSObject.Properties.Match('decimals').Count -and $field.PSObject.Properties.Match('Decimals').Count -and [int]$field.Decimals -ne [int]$col.decimals) {
            Write-AutoEmailValidationFail "  Field '$($col.name)' on list '$($listDef.name)' has decimals '$($field.Decimals)', expected '$($col.decimals)'"
            continue
          }
          if ($col.PSObject.Properties.Match('min').Count -and $field.PSObject.Properties.Match('MinimumValue').Count -and [double]$field.MinimumValue -ne [double]$col.min) {
            Write-AutoEmailValidationFail "  Field '$($col.name)' on list '$($listDef.name)' has min '$($field.MinimumValue)', expected '$($col.min)'"
            continue
          }
          if ($col.PSObject.Properties.Match('max').Count -and $field.PSObject.Properties.Match('MaximumValue').Count -and [double]$field.MaximumValue -ne [double]$col.max) {
            Write-AutoEmailValidationFail "  Field '$($col.name)' on list '$($listDef.name)' has max '$($field.MaximumValue)', expected '$($col.max)'"
            continue
          }
        }

        Write-Host "      [+] $($col.name) ($($field.TypeAsString))" -ForegroundColor DarkGreen
      }
    }

  } catch {
    Write-AutoEmailValidationFail "PnP check error: $($_.Exception.Message)"
  } finally {
    try { Disconnect-PnPOnline -ErrorAction SilentlyContinue } catch { }
  }
}

# ---- Summary ----
Write-Host ""
if ($failures -eq 0) {
  Write-Host "Tenant validation PASSED. Ready to flip SHADOW_MODE=false after observation period." -ForegroundColor Green
  Set-AutoEmailPhaseDone "validate-tenant"
  exit 0
} else {
  Write-Host "Tenant validation FAILED with $failures issue(s). Re-run the relevant provision-*.ps1 script." -ForegroundColor Red
  exit 1
}
