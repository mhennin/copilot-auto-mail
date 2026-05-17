<#
.SYNOPSIS
Copies a generated Power Automate flow prompt to the clipboard.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateSet('NA00','NA00S','NA01','NA02','NA10','NA11','NA20','NA30')]
    [string]$FlowId,

    [Parameter()]
    [string]$PromptRoot,

    [Parameter()]
    [switch]$OpenMaker
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not $PromptRoot) {
    $repoRoot = Split-Path -Parent $PSScriptRoot
    $candidates = @(
        (Join-Path $repoRoot 'power-automate\copilot-prompts'),
        (Join-Path $repoRoot 'PowerAutomateBuild\power-automate\copilot-prompts'),
        (Join-Path (Get-Location) 'power-automate\copilot-prompts'),
        (Join-Path (Get-Location) 'PowerAutomateBuild\power-automate\copilot-prompts')
    )

    $PromptRoot = $candidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if (-not $PromptRoot) {
        throw "Could not find power-automate\copilot-prompts. Run scripts\New-NoAdminWorkflowAssets.ps1 or scripts\Install-NoAdminEmailPoc.ps1 first."
    }
}

$promptPath = Join-Path $PromptRoot "$FlowId.txt"
if (-not (Test-Path -LiteralPath $promptPath)) {
    throw "Prompt not found: $promptPath. Run scripts\New-NoAdminWorkflowAssets.ps1 first."
}

$prompt = Get-Content -LiteralPath $promptPath -Raw
Set-Clipboard -Value $prompt
Write-Host "Copied $FlowId prompt to clipboard from $promptPath"

if ($OpenMaker) {
    Start-Process 'https://make.powerautomate.com/'
}
