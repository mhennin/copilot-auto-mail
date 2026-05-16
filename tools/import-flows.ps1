#requires -Version 7.0
<#
.SYNOPSIS
  Packs and imports the AutoEmailSolution Power Platform Solution into the
  target environment, then binds environment variables from provision-state.json.

.DESCRIPTION
  This script is meaningful only after at least one tenant has produced flow
  templates via `.\tools\export-flows.ps1`. If tools/flows/AutoEmailSolution/
  contains no Workflows/*.json, this script exits 0 with a pointer to the
  manual flow-building sections of SETUP.md — that is the expected first-run
  behavior, not an error.

  When templates are present:
    1. pac solution pack  → AutoEmailSolution.zip
    2. pac solution create-settings → writes deployment settings values
    3. validates connection references are bound
    4. pac solution import --settings-file → imports with environment values

  Import is intentionally gated because exported Power Automate flows can carry
  tenant-specific connection references and Copilot Studio agent IDs. Create the
  Graph/SharePoint connections and the five Copilot Studio agents first.

.PARAMETER EnvironmentUrl
  Power Platform environment URL like https://contoso.crm.dynamics.com.
  If omitted, uses the current pac environment.

.PARAMETER NonInteractive
  Skip confirmation prompts. Used by setup.ps1.

.PARAMETER SkipEnvBinding
  Pack and import only; don't create a deployment settings file for
  environment-variable values. Useful if you'll bind them by hand in the
  Power Platform admin UI.

.PARAMETER PrerequisitesReady
  Confirm the target tenant already has the Graph/SharePoint connections and
  five Copilot Studio agents needed by the imported flows.

.PARAMETER AllowUnboundConnectionReferences
  Continue even when the PAC deployment settings file has blank connection
  references. The safer default is to stop and let you fill the settings file.

.PARAMETER AllowUnboundEnvironmentVariables
  Continue even when an expected auto-email environment variable has no value.
  The safer default is to stop and let you fill the settings file.
#>
param(
  [string]$EnvironmentUrl,
  [switch]$NonInteractive,
  [switch]$SkipEnvBinding,
  [switch]$PrerequisitesReady,
  [switch]$AllowUnboundConnectionReferences,
  [switch]$AllowUnboundEnvironmentVariables
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot "_lib.ps1")

if ($NonInteractive) { Set-AutoEmailNonInteractive $true }

$solutionRoot = Join-Path $PSScriptRoot "flows\AutoEmailSolution"
$workflowsDir = Join-Path $solutionRoot "Workflows"

Write-AutoEmailHeader "auto-email flow import"

function Convert-AutoEmailInvariantString {
  param([Parameter(Mandatory)]$Value)

  if ($Value -is [bool]) {
    return $Value.ToString().ToLowerInvariant()
  }
  return [Convert]::ToString($Value, [Globalization.CultureInfo]::InvariantCulture)
}

function Get-AutoEmailObjectProperty {
  param(
    $Object,
    [Parameter(Mandatory)][string]$Name
  )

  if ($null -eq $Object) { return $null }
  if ($Object -is [hashtable]) { return $Object[$Name] }
  if ($Object.PSObject.Properties.Match($Name).Count) { return $Object.$Name }
  return $null
}

function Get-AutoEmailConfigValue {
  param(
    [Parameter(Mandatory)]$Manifest,
    [Parameter(Mandatory)][string]$Key
  )

  $configPath = Join-Path (Get-AutoEmailRoot) $Manifest.dayOne.configFile.path
  if (-not (Test-Path -LiteralPath $configPath)) { return $null }

  $config = Get-Content -Raw -LiteralPath $configPath
  $pattern = '(?m)^-\s*`' + [regex]::Escape($Key) + '`:\s*(.+?)\s*$'
  if ($config -match $pattern) {
    $value = $Matches[1].Trim()
    if ($value -and $value -notmatch '\{REPLACE_ME') { return $value }
  }
  return $null
}

function Get-AutoEmailFlowEnvironmentBindings {
  $manifest = Get-AutoEmailManifest
  $folderIds = Get-AutoEmailStateValue "outlook.folderIds"
  $siteUrl   = Get-AutoEmailStateValue "sharepoint.siteUrl"

  $bindings = @{}
  foreach ($e in $manifest.dayOne.environmentVariables) {
    $value = switch ($e.source) {
      'folder'  { Get-AutoEmailObjectProperty -Object $folderIds -Name $e.name }
      'site'    { $siteUrl }
      'literal' { $e.default }
      'config'  { Get-AutoEmailConfigValue -Manifest $manifest -Key $e.configKey }
      default   { $null }
    }

    if ($null -ne $value -and "$value" -ne '') {
      $bindings[$e.name] = Convert-AutoEmailInvariantString -Value $value
    } else {
      Write-AutoEmailWarn "No value available for env var '$($e.name)' (source: $($e.source)); bind manually."
    }
  }
  return $bindings
}

function Find-AutoEmailBindingValue {
  param(
    [Parameter(Mandatory)][hashtable]$Bindings,
    [Parameter(Mandatory)][string]$SchemaName
  )

  foreach ($name in $Bindings.Keys) {
    if ($SchemaName -eq $name -or $SchemaName -like "*_$name") {
      return $Bindings[$name]
    }
  }
  return $null
}

function Get-AutoEmailSettingsArray {
  param(
    [Parameter(Mandatory)]$Settings,
    [Parameter(Mandatory)][string]$PropertyName
  )

  if ($Settings.PSObject.Properties.Match($PropertyName).Count -and $null -ne $Settings.$PropertyName) {
    return @($Settings.$PropertyName)
  }
  return @()
}

function Get-AutoEmailUnboundConnectionReferences {
  param([Parameter(Mandatory)]$Settings)

  $unbound = New-Object System.Collections.Generic.List[string]
  foreach ($connectionRef in (Get-AutoEmailSettingsArray -Settings $Settings -PropertyName 'ConnectionReferences')) {
    $logicalName = [string](Get-AutoEmailObjectProperty -Object $connectionRef -Name 'LogicalName')
    if (-not $logicalName) { $logicalName = [string](Get-AutoEmailObjectProperty -Object $connectionRef -Name 'Name') }
    if (-not $logicalName) { $logicalName = '(unnamed connection reference)' }

    $connectionId = [string](Get-AutoEmailObjectProperty -Object $connectionRef -Name 'ConnectionId')
    $connectionName = [string](Get-AutoEmailObjectProperty -Object $connectionRef -Name 'ConnectionName')
    if ([string]::IsNullOrWhiteSpace($connectionId) -and [string]::IsNullOrWhiteSpace($connectionName)) {
      $unbound.Add($logicalName) | Out-Null
    }
  }

  return @($unbound)
}

# 1. Check templates are present.
$manifest = Get-AutoEmailManifest
$expectedFlowTemplateCount = @($manifest.dayOne.flows | Where-Object { $_.name -notlike 'Flow -1*' }).Count
$flowFiles = @()
if (Test-Path -LiteralPath $workflowsDir) {
  $flowFiles = Get-ChildItem -LiteralPath $workflowsDir -Filter "*.json" -File -ErrorAction SilentlyContinue
}
if (-not $flowFiles -or $flowFiles.Count -eq 0) {
  Write-Host ""
  Write-Host "No flow templates found in tools/flows/AutoEmailSolution/Workflows/." -ForegroundColor Yellow
  Write-Host ""
  Write-Host "This is expected on the first tenant. Build Flow 0 through Flow 3 by hand" -ForegroundColor White
  Write-Host "following SETUP.md sections 9-12, then run:" -ForegroundColor White
  Write-Host ""
  Write-Host "    .\tools\export-flows.ps1" -ForegroundColor White
  Write-Host ""
  Write-Host "to capture them here for re-use on future tenants." -ForegroundColor White
  Write-Host ""
  Write-Host "Leaving import-flows incomplete so setup.ps1 reminds you to build flows manually." -ForegroundColor DarkGray
  exit 0
}

if ($flowFiles.Count -lt $expectedFlowTemplateCount) {
  Write-AutoEmailFail "Only $($flowFiles.Count) flow template(s) found; expected $expectedFlowTemplateCount for Flow 0 through Flow 3." -FallbackSection "Sections 9-12 (export all reusable flows, then rerun export-flows.ps1)"
  exit 1
}
if ($flowFiles.Count -gt $expectedFlowTemplateCount) {
  Write-AutoEmailWarn "Found $($flowFiles.Count) flow template(s); expected $expectedFlowTemplateCount. Extra workflows will be packed too."
}

Write-AutoEmailStep "Found $($flowFiles.Count) flow template(s) under Workflows/"

if (-not $PrerequisitesReady) {
  if ($NonInteractive) {
    Write-AutoEmailWarn "Flow templates are present, but import prerequisites were not confirmed. Create the Graph/SharePoint connections and five Copilot Studio agents, then run .\tools\import-flows.ps1 -PrerequisitesReady."
    exit 0
  }

  $ready = Confirm-AutoEmailAction -Prompt "Have you created the target-tenant Graph/SharePoint connections and five Copilot Studio agents?"
  if (-not $ready) {
    Write-AutoEmailWarn "Skipping import. Create SETUP.md sections 6-7 prerequisites, then rerun .\tools\import-flows.ps1 -PrerequisitesReady."
    exit 0
  }
}

# 2. pac CLI
$pac = Get-Command pac -ErrorAction SilentlyContinue
if (-not $pac) {
  Write-AutoEmailFail "Power Platform CLI (pac) is required. Install with: winget install Microsoft.PowerPlatformCLI" -FallbackSection "Sections 9-12 (build flows manually)"
  exit 1
}
Write-AutoEmailStep "pac CLI: $($pac.Source)"

# 3. Environment selection
if ($EnvironmentUrl) {
  Write-Host ""
  Write-Host "Selecting environment $EnvironmentUrl..." -ForegroundColor White
  try {
    & pac env select --environment $EnvironmentUrl | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "pac env select exited $LASTEXITCODE" }
  } catch {
    Write-AutoEmailFail "Could not select environment: $($_.Exception.Message)" -FallbackSection "(check pac auth list; pac auth create --url ...)"
    exit 1
  }
}

# Confirm we're authenticated.
try {
  & pac env who 2>&1 | Out-Null
  if ($LASTEXITCODE -ne 0) {
    Write-Host ""
    Write-Host "pac is not authenticated. Run once:" -ForegroundColor Yellow
    Write-Host "    pac auth create --environment <env-url>" -ForegroundColor White
    Write-AutoEmailFail "pac not authenticated." -FallbackSection "Sections 9-12 (build flows manually)"
    exit 1
  }
  Write-AutoEmailStep "pac authenticated"
} catch {
  Write-AutoEmailFail "pac who failed: $($_.Exception.Message)" -FallbackSection "Sections 9-12"
  exit 1
}

# 4. Pack the solution.
$packPath = Join-Path $PSScriptRoot "flows\AutoEmailSolution.zip"
if (Test-Path -LiteralPath $packPath) { Remove-Item -LiteralPath $packPath -Force }

Write-Host ""
Write-Host "Packing solution..." -ForegroundColor White
try {
  & pac solution pack --zipfile $packPath --folder $solutionRoot --packagetype Unmanaged | Out-Host
  if ($LASTEXITCODE -ne 0) { throw "pac solution pack exited $LASTEXITCODE" }
  Write-AutoEmailStep "Packed $packPath"
} catch {
  Write-AutoEmailFail "Solution pack failed: $($_.Exception.Message)" -FallbackSection "Sections 9-12 (rebuild flows manually)"
  exit 1
}

# 5. Build deployment settings for environment-variable values.
$settingsPath = $null
if (-not $SkipEnvBinding) {
  $settingsPath = Join-Path $PSScriptRoot "flows\AutoEmailSolution-settings.json"
  if (Test-Path -LiteralPath $settingsPath) { Remove-Item -LiteralPath $settingsPath -Force }

  Write-Host ""
  Write-Host "Creating deployment settings for environment variables..." -ForegroundColor White
  try {
    & pac solution create-settings --solution-zip $packPath --settings-file $settingsPath | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "pac solution create-settings exited $LASTEXITCODE" }

    $settings = Get-Content -Raw -LiteralPath $settingsPath | ConvertFrom-Json
    if ($null -eq $settings) { throw "Generated settings file was empty." }

    $expectedEnvVarNames = @($manifest.dayOne.environmentVariables | ForEach-Object { $_.name })
    $bindings = Get-AutoEmailFlowEnvironmentBindings
    $matched = 0
    $unbound = @()

    $envVars = Get-AutoEmailSettingsArray -Settings $settings -PropertyName 'EnvironmentVariables'
    if ($envVars.Count -gt 0) {
      foreach ($envVar in $envVars) {
        $schemaName = [string](Get-AutoEmailObjectProperty -Object $envVar -Name 'SchemaName')
        if (-not $schemaName) { $schemaName = [string](Get-AutoEmailObjectProperty -Object $envVar -Name 'Name') }
        if (-not $schemaName) { continue }

        $value = Find-AutoEmailBindingValue -Bindings $bindings -SchemaName $schemaName
        if ($null -eq $value) {
          $expectedMatch = @($expectedEnvVarNames | Where-Object { $schemaName -eq $_ -or $schemaName -like "*_$_" } | Select-Object -First 1)
          if ($expectedMatch.Count -gt 0) { $unbound += $schemaName }
          continue
        }

        if ($envVar.PSObject.Properties.Match('Value').Count) {
          $envVar.Value = $value
        } else {
          $envVar | Add-Member -NotePropertyName Value -NotePropertyValue $value
        }
        Write-AutoEmailStep "$schemaName = $value"
        $matched++
      }
    }

    if ($unbound.Count -gt 0) {
      Write-AutoEmailWarn "Generated deployment settings have unbound auto-email variable(s): $($unbound -join ', ')."
      $settings | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $settingsPath -Encoding UTF8
      if (-not $AllowUnboundEnvironmentVariables) {
        Write-AutoEmailFail "Deployment settings have unbound auto-email environment variable(s): $($unbound -join ', ')." -FallbackSection "Re-run provisioning/config scripts, or fill values in $settingsPath"
        exit 1
      }
    }
    if ($matched -gt 0) {
      $settings | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $settingsPath -Encoding UTF8
      Write-AutoEmailStep "Deployment settings written to $settingsPath"
    } else {
      Write-AutoEmailWarn "No matching environment variables found in generated deployment settings; bind values manually after import."
    }

    $unboundConnectionRefs = Get-AutoEmailUnboundConnectionReferences -Settings $settings
    if ($unboundConnectionRefs.Count -gt 0) {
      $settings | ConvertTo-Json -Depth 20 | Set-Content -LiteralPath $settingsPath -Encoding UTF8
      if (-not $AllowUnboundConnectionReferences) {
        Write-AutoEmailFail "Deployment settings have unbound connection reference(s): $($unboundConnectionRefs -join ', ')." -FallbackSection "SETUP.md section 6 (create/remap Graph and SharePoint connections)"
        Write-AutoEmailWarn "PAC settings were written to $settingsPath. Fill the ConnectionReferences values or rerun with -AllowUnboundConnectionReferences if you intend to remap connections in the Power Automate UI immediately after import."
        exit 1
      }
      Write-AutoEmailWarn "Continuing with unbound connection reference(s): $($unboundConnectionRefs -join ', '). Imported flows may stay disabled until remapped."
    }
  } catch {
    Write-AutoEmailWarn "Could not create deployment settings: $($_.Exception.Message). Import will continue; bind values manually after import."
    $settingsPath = $null
  }
}

# 6. Import.
if (-not $NonInteractive) {
  $go = Confirm-AutoEmailAction -Prompt "Import solution into the current pac environment?" -DefaultYes
  if (-not $go) {
    Write-Host "Aborted before import. Packed zip remains at $packPath." -ForegroundColor Yellow
    exit 0
  }
}

Write-Host ""
Write-Host "Importing solution (this can take 1-2 minutes)..." -ForegroundColor White
try {
  $importArgs = @('solution', 'import', '--path', $packPath, '--publish-changes')
  if ($settingsPath) { $importArgs += @('--settings-file', $settingsPath) }
  & pac @importArgs | Out-Host
  if ($LASTEXITCODE -ne 0) { throw "pac solution import exited $LASTEXITCODE" }
  Write-AutoEmailStep "Solution imported"
} catch {
  Write-AutoEmailFail "Solution import failed: $($_.Exception.Message)" -FallbackSection "Sections 9-12 (rebuild flows manually; common cause: stale connection references that need remapping in Power Automate UI)"
  Write-AutoEmailWarn "If the error mentions connections, open each flow in Power Automate and remap the Graph + SharePoint connections, then turn the flow on."
  exit 1
}

Write-Host ""
Write-AutoEmailWarn "Open each imported flow in Power Automate and verify its connections resolve. Turn flows on individually after SHADOW_MODE testing."

Set-AutoEmailPhaseDone "import-flows"
Write-Host ""
Write-Host "Flow import complete. Run .\tools\validate-tenant.ps1 next." -ForegroundColor Green
