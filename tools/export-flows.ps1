#requires -Version 7.0
<#
.SYNOPSIS
  Captures the reusable auto-email flows from the current Power Platform environment
  into tools/flows/AutoEmailSolution/ for re-import on other tenants.

.DESCRIPTION
  Run this once you've built Flow 0 through Flow 3 by hand following SETUP.md
  sections 9-12 and confirmed they work end-to-end (VALIDATION.md). The captured
  templates can be checked into git and imported on a new tenant via
  `.\tools\import-flows.ps1`.

  Steps:
    1. pac solution export  → AutoEmailSolution.zip from the current env
    2. pac solution unpack  → unpacked source into tools/flows/AutoEmailSolution/
    3. Reminder to commit and review

  This requires a Power Platform Solution to already exist in the environment
  with the four reusable flows added to it. Flow -1 is handled by
  provision-outlook.ps1 instead of being exported as a reusable flow template.
  See README.md in this folder for the expected solution name.

.PARAMETER SolutionName
  Unique name of the solution in the source environment. Defaults to
  "AutoEmail".

.PARAMETER EnvironmentUrl
  Source environment URL. If omitted, uses the current pac environment.
#>
param(
  [string]$SolutionName = "AutoEmail",
  [string]$EnvironmentUrl
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot "_lib.ps1")

Write-AutoEmailHeader "auto-email flow export"

$manifest = Get-AutoEmailManifest
$expectedFlowTemplateCount = @($manifest.dayOne.flows | Where-Object { $_.name -notlike 'Flow -1*' }).Count

$pac = Get-Command pac -ErrorAction SilentlyContinue
if (-not $pac) {
  Write-AutoEmailFail "Power Platform CLI (pac) is required. Install with: winget install Microsoft.PowerPlatformCLI" -FallbackSection "(no fallback for export — pac is the only way)"
  exit 1
}

if ($EnvironmentUrl) {
  & pac env select --environment $EnvironmentUrl | Out-Host
  if ($LASTEXITCODE -ne 0) { exit 1 }
}

$flowsDir = Join-Path $PSScriptRoot "flows"
if (-not (Test-Path -LiteralPath $flowsDir)) {
  New-Item -ItemType Directory -Path $flowsDir | Out-Null
}
$tmpZip = Join-Path $flowsDir "AutoEmailSolution-export.zip"
if (Test-Path -LiteralPath $tmpZip) { Remove-Item -LiteralPath $tmpZip -Force }

Write-Host "Exporting solution '$SolutionName'..." -ForegroundColor White
try {
  & pac solution export --name $SolutionName --path $tmpZip --managed false --include "general,settings,autonumbering" | Out-Host
  if ($LASTEXITCODE -ne 0) { throw "pac solution export exited $LASTEXITCODE" }
  Write-AutoEmailStep "Exported to $tmpZip"
} catch {
  Write-AutoEmailFail "Export failed: $($_.Exception.Message)" -FallbackSection "(verify the solution exists; pac solution list)"
  exit 1
}

$unpackDest = Join-Path $PSScriptRoot "flows\AutoEmailSolution"
Write-Host ""
Write-Host "Unpacking into $unpackDest..." -ForegroundColor White
try {
  & pac solution unpack --zipfile $tmpZip --folder $unpackDest --packagetype Unmanaged --allowDelete | Out-Host
  if ($LASTEXITCODE -ne 0) { throw "pac solution unpack exited $LASTEXITCODE" }
  Write-AutoEmailStep "Unpacked"
} catch {
  Write-AutoEmailFail "Unpack failed: $($_.Exception.Message)" -FallbackSection "(rerun manually: pac solution unpack --zipfile <path> --folder <dest>)"
  exit 1
}

$workflowDir = Join-Path $unpackDest "Workflows"
$workflowFiles = @()
if (Test-Path -LiteralPath $workflowDir) {
  $workflowFiles = Get-ChildItem -LiteralPath $workflowDir -Filter "*.json" -File -ErrorAction SilentlyContinue
}
if ($workflowFiles.Count -lt $expectedFlowTemplateCount) {
  Write-AutoEmailFail "Export contains only $($workflowFiles.Count) workflow JSON file(s); expected $expectedFlowTemplateCount for Flow 0 through Flow 3." -FallbackSection "(add the missing flows to the Power Platform solution, then rerun export)"
  exit 1
}
if ($workflowFiles.Count -gt $expectedFlowTemplateCount) {
  Write-AutoEmailWarn "Export contains $($workflowFiles.Count) workflow JSON file(s); expected $expectedFlowTemplateCount. Review extras before committing."
}

Remove-Item -LiteralPath $tmpZip -Force -ErrorAction SilentlyContinue

Write-Host ""
Write-Host "Export complete. Next steps:" -ForegroundColor Green
Write-Host "  1. git status — review what changed under tools/flows/AutoEmailSolution/" -ForegroundColor White
Write-Host "  2. Scrub any tenant-specific GUIDs from flow JSON files that shouldn't be hard-coded" -ForegroundColor White
Write-Host "  3. git add tools/flows/AutoEmailSolution/ && git commit" -ForegroundColor White
