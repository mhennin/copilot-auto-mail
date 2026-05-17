<#
.SYNOPSIS
Creates the local or OneDrive folder structure for the no-admin email triage POC.

.DESCRIPTION
This script is the closest safe "push-button" setup for the no-admin architecture:
- Creates the EmailCopilotPOC folder structure.
- Creates EmailMemory.xlsx with all required tables.
- Creates MemoryBrief.txt.
- Generates Power Automate build specs/prompts and Copilot Studio notes.
- Validates the generated workbook structure.

It does not create cloud flows directly because Microsoft does not provide a stable,
documented, no-admin PowerShell command for creating arbitrary non-solution flows with
user connections already bound.
#>
[CmdletBinding()]
param(
    [Parameter()]
    [string]$RootPath,

    [Parameter()]
    [switch]$ForceWorkbook,

    [Parameter()]
    [switch]$OpenFolder
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not $RootPath) {
    if ($env:OneDriveCommercial) {
        $RootPath = Join-Path $env:OneDriveCommercial 'EmailCopilotPOC'
        Write-Host "Detected OneDrive for Business sync folder from OneDriveCommercial."
    }
    elseif ($env:OneDrive) {
        $RootPath = Join-Path $env:OneDrive 'EmailCopilotPOC'
        Write-Host "Detected OneDrive sync folder. Confirm this is your work OneDrive for Business folder before using it with Power Automate."
    }
    else {
        $RootPath = Join-Path (Get-Location) 'EmailCopilotPOC'
        Write-Warning "No OneDrive sync folder environment variable was detected. Creating a local EmailCopilotPOC folder. You must upload or move it to OneDrive for Business before building flows."
    }
}

$rootResolved = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($RootPath)

$folders = @(
    $rootResolved,
    (Join-Path $rootResolved 'BootstrapDocs'),
    (Join-Path $rootResolved 'PromptPackets'),
    (Join-Path $rootResolved 'Exports'),
    (Join-Path $rootResolved 'PowerAutomateBuild'),
    (Join-Path $rootResolved 'CopilotStudio')
)

foreach ($folder in $folders) {
    if (-not (Test-Path -LiteralPath $folder)) {
        New-Item -ItemType Directory -Path $folder | Out-Null
    }
}

$workbookPath = Join-Path $rootResolved 'EmailMemory.xlsx'
$workbookScript = Join-Path $PSScriptRoot 'New-EmailMemoryWorkbook.ps1'
if (-not (Test-Path -LiteralPath $workbookScript)) {
    throw "Workbook script not found: $workbookScript"
}

if ((Test-Path -LiteralPath $workbookPath) -and -not $ForceWorkbook) {
    Write-Host "Workbook already exists; leaving it unchanged: $workbookPath"
}
else {
    & $workbookScript -Path $workbookPath -Force:$ForceWorkbook
}

$validatorScript = Join-Path $PSScriptRoot 'Test-EmailMemoryWorkbook.ps1'
if (Test-Path -LiteralPath $validatorScript) {
    & $validatorScript -Path $workbookPath
}
else {
    Write-Warning "Workbook validator not found: $validatorScript"
}

$memoryBriefPath = Join-Path $rootResolved 'MemoryBrief.txt'
if (-not (Test-Path -LiteralPath $memoryBriefPath)) {
    @"
# Email Memory Brief
Generated: not yet refreshed

## User Profile
No active profile memory has been summarized yet.

## Active Projects
No active project memory has been summarized yet.

## People
No person memory has been summarized yet.

## Voice Rules
Initial rules are stored in EmailMemory.xlsx table VoiceRules.

## Routing Rules
Initial rules are stored in EmailMemory.xlsx table RoutingRules.
"@ | Set-Content -LiteralPath $memoryBriefPath -Encoding utf8
}

$assetScript = Join-Path $PSScriptRoot 'New-NoAdminWorkflowAssets.ps1'
if (-not (Test-Path -LiteralPath $assetScript)) {
    throw "Workflow asset script not found: $assetScript"
}

$assetRoot = Join-Path $rootResolved 'PowerAutomateBuild'
& $assetScript -OutputRoot $assetRoot

$installedScriptRoot = Join-Path $assetRoot 'scripts'
if (-not (Test-Path -LiteralPath $installedScriptRoot)) {
    New-Item -ItemType Directory -Path $installedScriptRoot | Out-Null
}
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Copy-FlowPrompt.ps1') -Destination $installedScriptRoot -Force
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Copy-CopilotStudioInstructions.ps1') -Destination $installedScriptRoot -Force

$repoAssetRoot = Split-Path -Parent $PSScriptRoot
& $assetScript -OutputRoot $repoAssetRoot

$summary = @"
No-admin Email Copilot POC setup created.

Root:
$rootResolved

Workbook:
$workbookPath

Memory brief:
$memoryBriefPath

Workflow build pack:
$(Join-Path $assetRoot 'power-automate\POWER_AUTOMATE_NO_ADMIN_BUILD_GUIDE.md')

Next steps:
1. Upload or sync this folder to OneDrive for Business if it is not already inside OneDrive.
2. Open EmailMemory.xlsx once in Excel and confirm the tables appear.
3. Run:
   pwsh -NoProfile -ExecutionPolicy Bypass -File .\scripts\Copy-FlowPrompt.ps1 -FlowId NA00 -OpenMaker
4. Paste the copied prompt into Power Automate Copilot, or use it as a manual build checklist.
5. Keep Config DryRun=true until you have reviewed the first logged decisions.

If you are working from the installed OneDrive build pack instead of this repo, run:
   pwsh -NoProfile -ExecutionPolicy Bypass -File "$(Join-Path $installedScriptRoot 'Copy-FlowPrompt.ps1')" -FlowId NA00 -OpenMaker
"@

Write-Host $summary

if ($OpenFolder) {
    Start-Process $rootResolved
}
