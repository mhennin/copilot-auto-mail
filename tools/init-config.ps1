#requires -Version 7.0
<#
.SYNOPSIS
  Interactive bootstrap for auto-email/00-Identity/_config.md.

.DESCRIPTION
  Prompts for each identity/organization/reserved-address value defined in
  setup-manifest.json, validates input against the per-field regex, and
  substitutes {REPLACE_ME:<key>} tokens in _config.md.

  Re-runnable: values whose tokens are already filled are skipped. Use -Force
  to re-prompt and replace every value.

.PARAMETER Force
  Re-prompt and overwrite even values that have already been set.
#>
param(
  [switch]$Force
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot "_lib.ps1")

$manifest = Get-AutoEmailManifest
$configRelPath = $manifest.dayOne.configFile.path
$configPath = Join-Path (Get-AutoEmailRoot) $configRelPath
$placeholders = $manifest.dayOne.configFile.placeholders

Write-AutoEmailHeader "auto-email config bootstrap"
Write-Host "This will fill in $configRelPath." -ForegroundColor White
Write-Host "You'll be prompted for $($placeholders.Count) values; each is validated." -ForegroundColor White

if (-not (Test-Path -LiteralPath $configPath)) {
  Write-AutoEmailFail "$configRelPath not found." -FallbackSection "Section 2 (Fill _config.md)"
  exit 1
}

$content = Get-Content -Raw -LiteralPath $configPath

# Group prompts by section for readability. Ordered so sections appear in manifest order.
$bySection = [ordered]@{}
foreach ($p in $placeholders) {
  if (-not $bySection.Contains($p.section)) { $bySection[$p.section] = New-Object System.Collections.Generic.List[object] }
  $bySection[$p.section].Add($p) | Out-Null
}

$updated = 0
$skipped = 0

foreach ($section in $bySection.Keys) {
  Write-Host ""
  Write-Host "-- $section --" -ForegroundColor Cyan
  foreach ($p in $bySection[$section]) {
    $token = "{REPLACE_ME:$($p.key)}"
    $tokenInFile = $content.Contains($token)
    $allowBlank = $false
    if ($p.PSObject.Properties.Match('allowBlank').Count) { $allowBlank = [bool]$p.allowBlank }

    if (-not $tokenInFile -and -not $Force) {
      Write-AutoEmailSkip "$($p.key) (already filled)"
      $skipped++
      continue
    }

    $value = Read-AutoEmailValidatedInput `
      -Prompt $p.prompt `
      -Example $p.example `
      -ValidationRegex $p.validation `
      -ValidationDescription $p.validationDescription `
      -AllowBlank:$allowBlank

    if ($tokenInFile) {
      $content = $content.Replace($token, $value)
      $updated++
      Write-AutoEmailStep "$($p.key) set"
    } else {
      # -Force: token already replaced. Best-effort line-level update under
      # the "- `key`:" pattern. If we can't find it, write a fallback note.
      $linePattern = "(?m)^(- ``$([regex]::Escape($p.key))``:\s*).+$"
      if ($content -match $linePattern) {
        $content = [regex]::Replace(
          $content,
          $linePattern,
          [System.Text.RegularExpressions.MatchEvaluator]{
            param($match)
            return $match.Groups[1].Value + $value
          }
        )
        $updated++
        Write-AutoEmailStep "$($p.key) set"
      } else {
        Write-AutoEmailWarn "Could not locate existing '$($p.key)' line to overwrite; leaving file unchanged for this key."
      }
    }
  }
}

Set-Content -LiteralPath $configPath -Value $content -Encoding UTF8

Write-Host ""
Write-Host "Updated $updated value(s); skipped $skipped already-set value(s)." -ForegroundColor Green

# Verify no tokens remain (unless user skipped some via -Force absence).
$remaining = ([regex]::Matches($content, '\{REPLACE_ME:[^}]+\}')).Count
if ($remaining -gt 0) {
  Write-AutoEmailWarn "$remaining {REPLACE_ME:...} token(s) still in $configRelPath. Re-run with -Force to overwrite, or edit manually."
} else {
  Write-AutoEmailStep "No {REPLACE_ME:...} tokens remain in $configRelPath"
}

# Run the existing KB validator to confirm.
Write-Host ""
Write-Host "Running validate-kb.ps1..." -ForegroundColor White
$validate = Join-Path $PSScriptRoot "validate-kb.ps1"
$pwsh = (Get-Process -Id $PID).Path
if (-not $pwsh) {
  $pwsh = (Get-Command pwsh -ErrorAction Stop).Source
}
& $pwsh -NoProfile -File $validate
$validateExitCode = $LASTEXITCODE
if ($validateExitCode -ne 0) {
  Write-AutoEmailFail "validate-kb.ps1 reported errors." -FallbackSection "Section 2 (Fill _config.md) and Section 4 (Drop Bootstrap Inputs)"
  exit 1
}

Set-AutoEmailPhaseDone "init-config"
Write-Host ""
Write-Host "Config bootstrap complete. Next: .\tools\provision-sharepoint.ps1" -ForegroundColor Green
