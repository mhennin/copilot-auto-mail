<#
.SYNOPSIS
Validates that EmailMemory.xlsx contains the expected sheets, tables, and headers.
#>
[CmdletBinding()]
param(
    [Parameter()]
    [string]$Path = (Join-Path (Get-Location) 'EmailMemory.xlsx')
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $Path)) {
    throw "Workbook not found: $Path"
}

$resolvedPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path)
$expected = [ordered]@{
    Config = @('SettingName','SettingValue','Description','Status')
    ProfileMemory = @('MemoryID','MemoryType','Title','Summary','Details','Confidence','Status','Source','LastReviewed','Unknowns')
    ProjectMemory = @('ProjectID','ProjectName','Aliases','Summary','Goals','Status','OpenIssues','OpenTodos','People','ResponseGuidance','Sources','Confidence','LastReviewed','Unknowns')
    PersonMemory = @('PersonID','DisplayName','EmailAddresses','Organization','Role','RelationshipToMe','Projects','InteractionSummary','TonePreferences','ResponseGuidance','Sources','Confidence','LastReviewed','Unknowns')
    VoiceRules = @('RuleID','RuleType','RuleName','Rule','AppliesTo','Examples','Confidence','Status','Sources')
    RoutingRules = @('RuleID','RuleName','Priority','Enabled','Bucket','SenderContains','SenderDomainContains','SubjectContains','BodyPreviewContains','RecipientPattern','Importance','HasAttachments','MinimumConfidence','Action','TargetFolder','Category','DraftTemplateID','Notes')
    DraftTemplates = @('DraftTemplateID','TemplateName','UseWhen','Body','Risk','Status')
    EmailDecisionLog = @('DecisionID','ReceivedDateTime','MessageID','ConversationID','InternetMessageID','From','To','Subject','BodyPreview','MatchedRuleIDs','Bucket','Confidence','ActionTaken','TargetFolder','Category','DraftCreated','PromptPacketPath','ReviewStatus','ReviewerCorrection','Notes')
    DigestQueue = @('DigestID','CreatedDateTime','MessageID','Sender','Subject','Bucket','Summary','WhyItMatters','SuggestedAction','IncludedInDigest','DigestSentDateTime')
    MemoryProposals = @('ProposalID','CreatedDateTime','SourceType','SourceReference','TargetTable','TargetRecordHint','ChangeType','ProposedSummary','ProposedDetails','Reason','Confidence','Risk','Status','ReviewerNotes')
    PromptQueue = @('PromptID','CreatedDateTime','PromptType','SourceReference','PromptText','ResponseJSON','Status','ReviewerNotes')
    SourceDocs = @('DocumentID','DocumentName','DocumentType','OneDrivePath','Summary','ProcessingStatus','CopilotPromptID','Notes')
}

Add-Type -AssemblyName System.IO.Compression.FileSystem

$temp = Join-Path ([System.IO.Path]::GetTempPath()) ("emailmemory_validate_" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $temp | Out-Null

try {
    [System.IO.Compression.ZipFile]::ExtractToDirectory($resolvedPath, $temp)

    $tableDirectory = Join-Path $temp 'xl\tables'
    if (-not (Test-Path -LiteralPath $tableDirectory)) {
        throw "Workbook has no xl\tables directory. The Excel tables are missing."
    }

    $actualTables = @{}
    foreach ($tableFile in Get-ChildItem -LiteralPath $tableDirectory -Filter '*.xml') {
        [xml]$tableXml = Get-Content -LiteralPath $tableFile.FullName -Raw
        $tableName = [string]$tableXml.table.displayName
        $columns = @($tableXml.table.tableColumns.tableColumn | ForEach-Object { [string]$_.name })
        $actualTables[$tableName] = $columns
    }

    $errors = New-Object System.Collections.Generic.List[string]
    foreach ($tableName in $expected.Keys) {
        if (-not $actualTables.ContainsKey($tableName)) {
            $errors.Add("Missing table: $tableName")
            continue
        }

        $expectedColumns = [string[]]$expected[$tableName]
        $actualColumns = [string[]]$actualTables[$tableName]
        if (($expectedColumns -join '|') -ne ($actualColumns -join '|')) {
            $errors.Add("Column mismatch in $tableName. Expected [$($expectedColumns -join ', ')], got [$($actualColumns -join ', ')].")
        }
    }

    if ($errors.Count -gt 0) {
        throw ($errors -join [Environment]::NewLine)
    }

    Write-Host "Workbook validation passed: $resolvedPath"
}
finally {
    Remove-Item -LiteralPath $temp -Recurse -Force
}
