#requires -Version 7.0
param(
  [switch]$SkipConfig,
  [switch]$Strict
)

$ErrorActionPreference = "Stop"

$Root = Resolve-Path (Join-Path $PSScriptRoot "..")
$ManifestPath = Join-Path $PSScriptRoot "setup-manifest.json"
$Manifest = Get-Content -Raw -LiteralPath $ManifestPath | ConvertFrom-Json

$errors = New-Object System.Collections.Generic.List[string]
$warnings = New-Object System.Collections.Generic.List[string]

function Add-Error([string]$Message) {
  $script:errors.Add($Message) | Out-Null
}

function Add-Warning([string]$Message) {
  $script:warnings.Add($Message) | Out-Null
}

function Read-RepoFile([string]$RelativePath) {
  $path = Join-Path $Root $RelativePath
  if (-not (Test-Path -LiteralPath $path)) {
    Add-Error "Missing required file: $RelativePath"
    return ""
  }
  return Get-Content -Raw -LiteralPath $path
}

function Assert-Contains([string]$RelativePath, [string]$Content, [string]$Needle) {
  if ($Content -notlike "*$Needle*") {
    Add-Error "$RelativePath is missing '$Needle'"
  }
}

$requiredFiles = @(
  "SETUP.md",
  "SETUP_PHASE2.md",
  "VALIDATION.md",
  "prompts/auto-email-classifier.txt",
  "auto-email/README.md",
  "auto-email/00-Identity/_config.md",
  "auto-email/40-Operations/triage-and-routing.md",
  "auto-email/40-Operations/conventions.md"
)

foreach ($file in $requiredFiles) {
  $null = Read-RepoFile $file
}

if (-not $SkipConfig) {
  $config = Read-RepoFile "auto-email/00-Identity/_config.md"
  # Match both the legacy "{REPLACE_ME — e.g., ...}" and canonical "{REPLACE_ME:key}".
  if ($config -match "\{REPLACE_ME([:\s—]|\})") {
    Add-Error "auto-email/00-Identity/_config.md still contains {REPLACE_ME...} tokens; run .\tools\init-config.ps1 or fill them manually before running Flow 0."
  }
} else {
  Add-Warning "Skipped _config.md placeholder check because -SkipConfig was supplied."
}

$setup = Read-RepoFile "SETUP.md"
$phase2 = Read-RepoFile "SETUP_PHASE2.md"
$triageAndRouting = Read-RepoFile "auto-email/40-Operations/triage-and-routing.md"
$validation = Read-RepoFile "VALIDATION.md"

# Lists and agents are now objects with .name (schemaVersion >= 2.0). Handle legacy string form too.
function Get-ManifestNames($items) {
  return @($items | ForEach-Object {
    if ($_ -is [string]) { $_ } else { $_.name }
  })
}

$listNames = Get-ManifestNames $Manifest.dayOne.lists
foreach ($list in $listNames) {
  Assert-Contains "SETUP.md" $setup $list
}

$agentNames = Get-ManifestNames $Manifest.dayOne.agents
foreach ($agent in $agentNames) {
  Assert-Contains "SETUP.md" $setup $agent
}

foreach ($folder in $Manifest.dayOne.folders) {
  Assert-Contains "SETUP.md" $setup $folder.name
  Assert-Contains "auto-email/40-Operations/triage-and-routing.md" $triageAndRouting $folder.name
  Assert-Contains "SETUP.md" $setup $folder.environmentVariable
}

foreach ($category in $Manifest.dayOne.categories) {
  Assert-Contains "SETUP.md" $setup $category.userLabel
  Assert-Contains "SETUP.md" $setup $category.internalCategory
  Assert-Contains "auto-email/40-Operations/triage-and-routing.md" $triageAndRouting $category.outlookCategory
  Assert-Contains "auto-email/40-Operations/triage-and-routing.md" $triageAndRouting $category.internalCategory
}

# Column-count drift check: each SETUP.md list section should contain a row per
# manifest column. Keep this section-scoped so a column on one list cannot hide
# a missing row on another list.
foreach ($listDef in $Manifest.dayOne.lists) {
  if ($listDef -isnot [string] -and $listDef.PSObject.Properties.Match('columns').Count) {
    $listSectionPattern = "(?ms)^####\s+``$([regex]::Escape($listDef.name))``\s*$.*?(?=^####\s+``|^###\s+|^##\s+|\z)"
    $listSectionMatch = [regex]::Match($setup, $listSectionPattern)
    if (-not $listSectionMatch.Success) {
      Add-Error "SETUP.md has no list section for '$($listDef.name)' (manifest schema drift)."
      continue
    }
    $listSection = $listSectionMatch.Value
    foreach ($col in $listDef.columns) {
      if ($listSection -notmatch "(?m)^\|\s*$([regex]::Escape($col.name))\s*\|") {
        Add-Error "SETUP.md has no row for column '$($col.name)' under list '$($listDef.name)' (manifest schema drift)."
      }
    }
  }
}

foreach ($feature in $Manifest.phase2.features) {
  Assert-Contains "SETUP_PHASE2.md" $phase2 $feature
}

$dayOneDocs = @(
  "SETUP.md",
  "VALIDATION.md",
  "auto-email/README.md",
  "auto-email/_bootstrap-inputs/README.md",
  "auto-email/40-Operations/conventions.md",
  "auto-email/40-Operations/triage-and-routing.md"
)

foreach ($relativePath in $dayOneDocs) {
  $content = Read-RepoFile $relativePath
  foreach ($term in $Manifest.deprecatedTerms) {
    if ($content -like "*$term*") {
      Add-Error "$relativePath contains deprecated or phase-two-required wording: '$term'"
    }
  }
}

$productPattern = '(?i)\b' + 'S' + 'ane(box|NoReplies|Reminders)?\b'

$repoMarkdown = Get-ChildItem -LiteralPath $Root -Recurse -File -Include *.md |
  Where-Object {
    $_.FullName -notlike "*\.git\*" -and
    $_.FullName -notlike "*SETUP_PHASE2.md"
  }

foreach ($file in $repoMarkdown) {
  $text = Get-Content -Raw -LiteralPath $file.FullName
  if ($text -match $productPattern) {
    Add-Error "$($file.FullName.Substring($Root.Path.Length + 1)) contains product-derived naming."
  }
}

if ($validation -notmatch "Day One" -or $validation -notmatch "Phase 2") {
  Add-Error "VALIDATION.md must have separate Day One and Phase 2 sections."
}

# -Strict: also require provision-state.json to be populated for every phase that affects the tenant.
if ($Strict) {
  $statePath = Join-Path $PSScriptRoot "provision-state.json"
  if (-not (Test-Path -LiteralPath $statePath)) {
    Add-Error "Strict mode: tools/provision-state.json missing. Run .\tools\setup.ps1 to provision the tenant."
  } else {
    $state = Get-Content -Raw -LiteralPath $statePath | ConvertFrom-Json
    $requiredKeys = @(
      'sharepoint.siteUrl', 'sharepoint.pnpClientId', 'sharepoint.listIds',
      'outlook.folderIds'
    )
    foreach ($k in $requiredKeys) {
      $node = $state
      foreach ($seg in ($k -split '\.')) {
        if ($null -eq $node -or -not $node.PSObject.Properties.Match($seg).Count) {
          Add-Error "Strict mode: provision-state.json missing '$k'."
          $node = $null
          break
        }
        $node = $node.$seg
      }
    }
  }
}

if ($warnings.Count -gt 0) {
  Write-Host "Warnings:" -ForegroundColor Yellow
  foreach ($warning in $warnings) {
    Write-Host " - $warning" -ForegroundColor Yellow
  }
}

if ($errors.Count -gt 0) {
  Write-Host "Validation failed:" -ForegroundColor Red
  foreach ($err in $errors) {
    Write-Host " - $err" -ForegroundColor Red
  }
  exit 1
}

Write-Host "Validation passed." -ForegroundColor Green
