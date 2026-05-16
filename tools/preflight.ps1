#requires -Version 7.0
<#
.SYNOPSIS
  Verifies the local machine is ready to run the auto-email provisioning scripts.

.DESCRIPTION
  Checks PowerShell version, execution policy, internet reachability, required
  PS modules, and the optional Power Platform CLI. Offers to install missing
  PS modules with a Y/n consent prompt (no admin required).

  Prints a green checklist or specific remediation steps. Records completion
  in tools/provision-state.json so setup.ps1 can skip on resume.

.PARAMETER NonInteractive
  Install missing modules without prompting. Used by setup.ps1.

.PARAMETER SkipPac
  Do not warn about Power Platform CLI. Useful if you plan to build flows manually.
#>
param(
  [switch]$NonInteractive,
  [switch]$SkipPac
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot "_lib.ps1")

if ($NonInteractive) { Set-AutoEmailNonInteractive $true }

$manifest = Get-AutoEmailManifest
$prereqs = $manifest.prerequisites

Write-AutoEmailHeader "auto-email preflight"
Write-Host "Verifying your machine is ready to provision the assistant." -ForegroundColor White

$failures = 0

# 1. PowerShell version
$minPs = [Version]$prereqs.powerShellMinVersion
if (Test-AutoEmailPSVersion -Minimum $minPs) {
  Write-AutoEmailStep "PowerShell $($PSVersionTable.PSVersion) (need $minPs+)"
} else {
  $failures++
}

# 2. Execution policy
if (Test-AutoEmailExecutionPolicy) {
  Write-AutoEmailStep "Execution policy: $(Get-ExecutionPolicy) (effective)"
} else {
  $failures++
}

# 3. Internet
Write-Host ""
Write-Host "Checking network..." -ForegroundColor White
if (-not (Test-AutoEmailInternet)) { $failures++ }

# 4. Required modules
Write-Host ""
Write-Host "Checking PowerShell modules..." -ForegroundColor White
foreach ($mod in $prereqs.requiredModules) {
  $ok = Install-AutoEmailModule -Name $mod.name -MinimumVersion $mod.minVersion -NonInteractive:$NonInteractive
  if (-not $ok) { $failures++ }
}

# 5. Optional pac CLI
if (-not $SkipPac) {
  Write-Host ""
  Write-Host "Checking optional tools..." -ForegroundColor White
  $null = Test-AutoEmailPacCli  # Warning only; not a hard failure.
}

# Summary
Write-Host ""
if ($failures -eq 0) {
  Write-Host "Preflight PASSED. You're ready to run:" -ForegroundColor Green
  Write-Host "  .\tools\setup.ps1" -ForegroundColor White
  Set-AutoEmailPhaseDone "preflight"
  exit 0
} else {
  Write-Host "Preflight FAILED with $failures issue(s). Resolve the items above and re-run:" -ForegroundColor Red
  Write-Host "  .\tools\preflight.ps1" -ForegroundColor White
  exit 1
}
