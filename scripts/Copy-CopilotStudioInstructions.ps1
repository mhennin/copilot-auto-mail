<#
.SYNOPSIS
Copies the no-admin Copilot Studio agent instructions to the clipboard.
#>
[CmdletBinding()]
param(
    [Parameter()]
    [string]$InstructionsPath,

    [Parameter()]
    [switch]$OpenCopilotStudio
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not $InstructionsPath) {
    $repoRoot = Split-Path -Parent $PSScriptRoot
    $candidates = @(
        (Join-Path $repoRoot 'copilot-studio\EmailMemorySteward.instructions.txt'),
        (Join-Path $repoRoot 'PowerAutomateBuild\copilot-studio\EmailMemorySteward.instructions.txt'),
        (Join-Path (Get-Location) 'copilot-studio\EmailMemorySteward.instructions.txt'),
        (Join-Path (Get-Location) 'PowerAutomateBuild\copilot-studio\EmailMemorySteward.instructions.txt')
    )

    $InstructionsPath = $candidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if (-not $InstructionsPath) {
        throw "Could not find EmailMemorySteward.instructions.txt. Run scripts\New-NoAdminWorkflowAssets.ps1 or scripts\Install-NoAdminEmailPoc.ps1 first."
    }
}

if (-not (Test-Path -LiteralPath $InstructionsPath)) {
    throw "Instructions not found: $InstructionsPath. Run scripts\New-NoAdminWorkflowAssets.ps1 first."
}

$instructions = Get-Content -LiteralPath $InstructionsPath -Raw
Set-Clipboard -Value $instructions
Write-Host "Copied Copilot Studio instructions to clipboard from $InstructionsPath"

if ($OpenCopilotStudio) {
    Start-Process 'https://copilotstudio.microsoft.com/'
}
