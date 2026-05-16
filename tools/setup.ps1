#requires -Version 7.0
<#
.SYNOPSIS
  One-command orchestrator for the auto-email day-one build.

.DESCRIPTION
  Runs the provisioning scripts in order:
    1. preflight        — environment checks + module installs
    2. init-config      — fill _config.md
    3. provision-sharepoint
    4. provision-outlook
    5. validate-tenant
    6. import-flows     — optional and gated on connection/agent readiness

  Resumable: each phase records completion in tools/provision-state.json.
  Re-running skips phases already marked done unless -Force is passed.

  Between phases, you'll be prompted to continue. Ctrl-C is safe at any
  prompt — state is preserved.

.PARAMETER Force
  Re-run every phase even if it already completed successfully.

.PARAMETER SkipFlows
  Skip the optional Power Automate import phase. Use this if you plan to
  build or import Flow 0 through Flow 3 after creating connections and agents.

.PARAMETER NonInteractive
  Auto-accept module installs and skip setup confirmation prompts.
  Required config, tenant, sign-in, and import values can still prompt because
  those have no safe defaults.

.EXAMPLE
  .\tools\setup.ps1
    Interactive walk-through, ~15 minutes for the happy path.

.EXAMPLE
  .\tools\setup.ps1 -SkipFlows -NonInteractive
    Run phases 1-5 with setup/module prompts skipped; build flows by hand.
#>
param(
  [switch]$Force,
  [switch]$SkipFlows,
  [switch]$NonInteractive
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot "_lib.ps1")

if ($NonInteractive) { Set-AutoEmailNonInteractive $true }

$tools = Get-AutoEmailToolsDir

$phases = @(
  @{ Name = 'preflight';            Script = 'preflight.ps1';            Required = $true  }
  @{ Name = 'init-config';          Script = 'init-config.ps1';          Required = $true  }
  @{ Name = 'provision-sharepoint'; Script = 'provision-sharepoint.ps1'; Required = $true  }
  @{ Name = 'provision-outlook';    Script = 'provision-outlook.ps1';    Required = $true  }
  @{ Name = 'validate-tenant';      Script = 'validate-tenant.ps1';      Required = $true  }
  @{ Name = 'import-flows';         Script = 'import-flows.ps1';         Required = $false }
)

$pwsh = (Get-Process -Id $PID).Path
if (-not $pwsh) {
  $pwsh = (Get-Command pwsh -ErrorAction Stop).Source
}

function Get-AutoEmailSetupPhaseArgs {
  param([Parameter(Mandatory)][string]$PhaseName)

  $phaseArgs = @()
  switch ($PhaseName) {
    'preflight' {
      if ($NonInteractive) { $phaseArgs += '-NonInteractive' }
      if ($SkipFlows) { $phaseArgs += '-SkipPac' }
    }
    'init-config' {
      if ($Force) { $phaseArgs += '-Force' }
    }
    { $_ -in @('provision-sharepoint', 'provision-outlook', 'validate-tenant', 'import-flows') } {
      if ($NonInteractive) { $phaseArgs += '-NonInteractive' }
    }
  }
  return $phaseArgs
}

Write-Host ""
Write-Host "===========================================" -ForegroundColor Cyan
Write-Host " auto-email day-one build orchestrator" -ForegroundColor Cyan
Write-Host "===========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "You'll be walked through $($phases.Count) phases." -ForegroundColor White
Write-Host "Each phase is resumable — Ctrl-C is safe; state lives in tools/provision-state.json." -ForegroundColor White

$phaseNum = 0
foreach ($p in $phases) {
  $phaseNum++

  if ($p.Name -eq 'import-flows' -and $SkipFlows) {
    Write-Host ""
    Write-Host "Phase $phaseNum of $($phases.Count): $($p.Name) — SKIPPED (-SkipFlows). Build flows manually using SETUP.md sections 9-12." -ForegroundColor DarkGray
    continue
  }

  if ((Test-AutoEmailPhaseDone $p.Name) -and -not $Force) {
    Write-Host ""
    Write-Host "Phase $phaseNum of $($phases.Count): $($p.Name) — already done (use -Force to re-run)." -ForegroundColor DarkGray
    continue
  }

  Write-Host ""
  Write-Host "---" -ForegroundColor Cyan
  Write-Host "Phase $phaseNum of $($phases.Count): $($p.Name)" -ForegroundColor Cyan
  Write-Host "---" -ForegroundColor Cyan

  if (-not $NonInteractive -and $phaseNum -gt 1) {
    $go = Confirm-AutoEmailAction -Prompt "  Run this phase now?" -DefaultYes
    if (-not $go) {
      Write-Host "  Stopped before phase '$($p.Name)'. Resume any time with .\tools\setup.ps1" -ForegroundColor Yellow
      exit 0
    }
  }

  $scriptPath = Join-Path $tools $p.Script
  if (-not (Test-Path -LiteralPath $scriptPath)) {
    if (-not $p.Required) {
      Write-AutoEmailWarn "Optional script $($p.Script) not found; skipping."
      continue
    }
    Write-AutoEmailFail "Required script $($p.Script) not found." -FallbackSection "Prerequisites"
    exit 1
  }

  $phaseArgs = Get-AutoEmailSetupPhaseArgs -PhaseName $p.Name

  try {
    & $pwsh -NoProfile -File $scriptPath @phaseArgs
    $exitCode = $LASTEXITCODE
    if ($exitCode -ne 0) {
      Write-Host ""
      Write-Host "Phase '$($p.Name)' exited with code $exitCode." -ForegroundColor Red
      if (-not $p.Required) {
        Write-AutoEmailWarn "Phase was optional; continuing."
        continue
      }
      Write-Host "Resolve the issue above and re-run .\tools\setup.ps1 to resume." -ForegroundColor Yellow
      exit $exitCode
    }
  } catch {
    Write-AutoEmailFail "Phase '$($p.Name)' threw: $($_.Exception.Message)" -FallbackSection "(see error above; resume with .\tools\setup.ps1)"
    if ($p.Required) { exit 1 }
  }
}

Write-Host ""
$flowsImported = Test-AutoEmailPhaseDone 'import-flows'
Write-Host "===========================================" -ForegroundColor Green
if ($flowsImported) {
  Write-Host " auto-email day-one build complete" -ForegroundColor Green
} else {
  Write-Host " auto-email tenant foundations complete" -ForegroundColor Green
}
Write-Host "===========================================" -ForegroundColor Green
Write-Host ""
if (-not $flowsImported) {
  Write-Host "Next manual steps (no public API available):" -ForegroundColor White
  Write-Host "  1. Create the Graph HTTP-with-Entra-ID connection (SETUP.md section 6)" -ForegroundColor White
  Write-Host "  2. Create the 5 Copilot Studio agents (SETUP.md section 7)" -ForegroundColor White
  Write-Host "  3. Build or import Flow 0 through Flow 3 (SETUP.md sections 9-12)" -ForegroundColor White
  Write-Host "     If templates exist: .\tools\import-flows.ps1 -PrerequisitesReady" -ForegroundColor White
} else {
  Write-Host "Next manual step: open each imported flow in Power Automate, confirm connections and agent actions, then turn flows on for validation." -ForegroundColor White
}
Write-Host ""
Write-Host "Then run the Day-One smoke tests in VALIDATION.md before flipping SHADOW_MODE=false." -ForegroundColor White
