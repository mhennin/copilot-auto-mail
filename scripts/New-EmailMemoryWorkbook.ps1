<# 
.SYNOPSIS
Creates the no-admin EmailMemory.xlsx workbook with all required sheets and Excel tables.

.DESCRIPTION
This script writes a valid .xlsx file directly using Open XML package parts. It does not
require Excel, ImportExcel, PowerShell Gallery modules, admin rights, Dataverse, or Graph.

The workbook is intended to be uploaded to OneDrive for Business and used by the
Power Automate flows described in SETUP_NO_ADMIN.md.
#>
[CmdletBinding()]
param(
    [Parameter()]
    [string]$Path = (Join-Path (Get-Location) 'EmailMemory.xlsx'),

    [Parameter()]
    [switch]$Force
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function ConvertTo-ExcelColumnName {
    param([Parameter(Mandatory)][int]$Number)

    $name = ''
    while ($Number -gt 0) {
        $mod = ($Number - 1) % 26
        $name = ([char](65 + $mod)) + $name
        $Number = [math]::Floor(($Number - $mod) / 26)
    }
    return $name
}

function ConvertTo-XmlText {
    param([AllowNull()][object]$Value)

    if ($null -eq $Value) {
        return ''
    }

    return [System.Security.SecurityElement]::Escape([string]$Value)
}

function New-InlineStringCellXml {
    param(
        [Parameter(Mandatory)][int]$Column,
        [Parameter(Mandatory)][int]$Row,
        [AllowNull()][object]$Value
    )

    $address = "$(ConvertTo-ExcelColumnName -Number $Column)$Row"
    $text = if ($null -eq $Value) { '' } else { [string]$Value }
    $escaped = ConvertTo-XmlText $text
    $space = if ($text -match '^\s|\s$') { ' xml:space="preserve"' } else { '' }

    return "<c r=""$address"" t=""inlineStr""><is><t$space>$escaped</t></is></c>"
}

function New-WorksheetXml {
    param(
        [Parameter(Mandatory)][hashtable]$Table,
        [Parameter(Mandatory)][int]$TableId
    )

    $columns = [string[]]$Table.Columns
    $rows = [System.Collections.Generic.List[object]]::new()
    $rows.Add($columns) | Out-Null
    foreach ($row in $Table.Rows) {
        $rows.Add($row) | Out-Null
    }

    $lastColumn = ConvertTo-ExcelColumnName -Number $columns.Count
    $lastRow = [math]::Max(1, $rows.Count)
    $tableRef = "A1:$lastColumn$lastRow"

    $rowXml = New-Object System.Collections.Generic.List[string]
    for ($r = 0; $r -lt $rows.Count; $r++) {
        $rowNumber = $r + 1
        $cells = New-Object System.Collections.Generic.List[string]
        $rowItem = $rows[$r]
        if ($rowItem -is [array]) {
            [object[]]$rowValues = $rowItem
        }
        else {
            [object[]]$rowValues = @($rowItem)
        }
        for ($c = 0; $c -lt $columns.Count; $c++) {
            $value = if ($c -lt $rowValues.Count) { $rowValues[$c] } else { '' }
            $cells.Add((New-InlineStringCellXml -Column ($c + 1) -Row $rowNumber -Value $value))
        }
        $rowXml.Add("<row r=""$rowNumber"">$($cells -join '')</row>")
    }

    $dimension = $tableRef
    $sheetData = $rowXml -join ''
    $freezePane = '<pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/>'

    return @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
  <dimension ref="$dimension"/>
  <sheetViews>
    <sheetView workbookViewId="0">
      $freezePane
    </sheetView>
  </sheetViews>
  <sheetFormatPr defaultRowHeight="15"/>
  <cols>
    <col min="1" max="$($columns.Count)" width="22" customWidth="1"/>
  </cols>
  <sheetData>$sheetData</sheetData>
  <tableParts count="1">
    <tablePart r:id="rId1"/>
  </tableParts>
</worksheet>
"@
}

function New-TableXml {
    param(
        [Parameter(Mandatory)][hashtable]$Table,
        [Parameter(Mandatory)][int]$TableId
    )

    $columns = [string[]]$Table.Columns
    $lastColumn = ConvertTo-ExcelColumnName -Number $columns.Count
    $lastRow = [math]::Max(1, 1 + $Table.Rows.Count)
    $tableRef = "A1:$lastColumn$lastRow"

    $columnXml = New-Object System.Collections.Generic.List[string]
    for ($i = 0; $i -lt $columns.Count; $i++) {
        $columnId = $i + 1
        $name = ConvertTo-XmlText $columns[$i]
        $columnXml.Add("<tableColumn id=""$columnId"" name=""$name""/>")
    }

    $nameEscaped = ConvertTo-XmlText $Table.Name
    $columnsJoined = $columnXml -join ''

    return @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<table xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" id="$TableId" name="$nameEscaped" displayName="$nameEscaped" ref="$tableRef" totalsRowShown="0">
  <autoFilter ref="$tableRef"/>
  <tableColumns count="$($columns.Count)">$columnsJoined</tableColumns>
  <tableStyleInfo name="TableStyleMedium2" showFirstColumn="0" showLastColumn="0" showRowStripes="1" showColumnStripes="0"/>
</table>
"@
}

function Add-ZipEntry {
    param(
        [Parameter(Mandatory)][System.IO.Compression.ZipArchive]$Zip,
        [Parameter(Mandatory)][string]$EntryName,
        [Parameter(Mandatory)][string]$Content
    )

    $entry = $Zip.CreateEntry($EntryName)
    $stream = $entry.Open()
    try {
        $encoding = [System.Text.UTF8Encoding]::new($false)
        $writer = [System.IO.StreamWriter]::new($stream, $encoding)
        try {
            $writer.Write($Content)
        }
        finally {
            $writer.Dispose()
        }
    }
    finally {
        $stream.Dispose()
    }
}

$tables = @(
    @{
        Name = 'Config'
        Sheet = 'Config'
        Columns = @('SettingName','SettingValue','Description','Status')
        Rows = @(
            @('WorkbookVersion','1.0','Template version.','Active'),
            @('DryRun','true','If true, log only and do not move or draft.','Active'),
            @('AllowFolderMoves','false','Enable only after log-only calibration.','Active'),
            @('AllowTemplateDrafts','false','Enables simple template drafts only.','Active'),
            @('DigestTimesLocal','08:00,12:00,16:00','Digest schedule.','Active'),
            @('BootstrapHistoryDays','90','First history scan range.','Active'),
            @('MaxEmailsPerRun','50','Keep Excel connector runs small.','Active'),
            @('InternalDomain','example.com','Replace with your company domain.','Active'),
            @('MoveConfidenceThreshold','0.90','Deterministic rule confidence required to move.','Active'),
            @('DraftConfidenceThreshold','0.95','Deterministic rule confidence required to draft.','Active')
        )
    },
    @{
        Name = 'ProfileMemory'
        Sheet = 'ProfileMemory'
        Columns = @('MemoryID','MemoryType','Title','Summary','Details','Confidence','Status','Source','LastReviewed','Unknowns')
        Rows = @()
    },
    @{
        Name = 'ProjectMemory'
        Sheet = 'ProjectMemory'
        Columns = @('ProjectID','ProjectName','Aliases','Summary','Goals','Status','OpenIssues','OpenTodos','People','ResponseGuidance','Sources','Confidence','LastReviewed','Unknowns')
        Rows = @()
    },
    @{
        Name = 'PersonMemory'
        Sheet = 'PersonMemory'
        Columns = @('PersonID','DisplayName','EmailAddresses','Organization','Role','RelationshipToMe','Projects','InteractionSummary','TonePreferences','ResponseGuidance','Sources','Confidence','LastReviewed','Unknowns')
        Rows = @()
    },
    @{
        Name = 'VoiceRules'
        Sheet = 'VoiceRules'
        Columns = @('RuleID','RuleType','RuleName','Rule','AppliesTo','Examples','Confidence','Status','Sources')
        Rows = @(
            @('VR-001','Tone','Concise professional','Prefer concise, direct replies with clear next steps.','All','','Medium','Active','Initial template'),
            @('VR-002','Structure','Use bullets for multi-part replies','Use short bullets when answering more than one question.','Project replies','','Medium','Active','Initial template'),
            @('VR-003','Boundary','Do not overcommit','Do not promise dates, decisions, or ownership unless explicitly known.','All','','High','Active','Initial template')
        )
    },
    @{
        Name = 'RoutingRules'
        Sheet = 'RoutingRules'
        Columns = @('RuleID','RuleName','Priority','Enabled','Bucket','SenderContains','SenderDomainContains','SubjectContains','BodyPreviewContains','RecipientPattern','Importance','HasAttachments','MinimumConfidence','Action','TargetFolder','Category','DraftTemplateID','Notes')
        Rows = @(
            @('RR-001','Direct question to me','10','true','Needs My Judgment','','','?','','','','','0.80','Categorize','','AI: Needs Judgment','','Conservative starter rule.'),
            @('RR-002','Newsletter digest','50','true','Digest','newsletter','','','','','','','0.95','Log Only','Inbox/_AI Triage/Digest','AI: Digest','','Enable Move only after calibration.'),
            @('RR-003','No reply automated','60','true','Auto-Junk','no-reply','','','','','','','0.98','Log Only','Inbox/_AI Triage/Auto-Junk','AI: Auto-Junk','','Never delete automatically.'),
            @('RR-004','Copilot review candidate','80','true','Prompt Queue','','','','','','','','0.50','Prompt Queue','Inbox/_AI Triage/Prompt Queue','AI: Prompt Queue','','Fallback review queue.')
        )
    },
    @{
        Name = 'DraftTemplates'
        Sheet = 'DraftTemplates'
        Columns = @('DraftTemplateID','TemplateName','UseWhen','Body','Risk','Status')
        Rows = @(
            @('DT-ACK','Acknowledge and review','A direct request needs acknowledgment, but the final answer requires judgment.','Thanks for sending this. I will review and follow up.','Low','Active')
        )
    },
    @{
        Name = 'EmailDecisionLog'
        Sheet = 'EmailDecisionLog'
        Columns = @('DecisionID','ReceivedDateTime','MessageID','ConversationID','InternetMessageID','From','To','Subject','BodyPreview','MatchedRuleIDs','Bucket','Confidence','ActionTaken','TargetFolder','Category','DraftCreated','PromptPacketPath','ReviewStatus','ReviewerCorrection','Notes')
        Rows = @()
    },
    @{
        Name = 'DigestQueue'
        Sheet = 'DigestQueue'
        Columns = @('DigestID','CreatedDateTime','MessageID','Sender','Subject','Bucket','Summary','WhyItMatters','SuggestedAction','IncludedInDigest','DigestSentDateTime')
        Rows = @()
    },
    @{
        Name = 'MemoryProposals'
        Sheet = 'MemoryProposals'
        Columns = @('ProposalID','CreatedDateTime','SourceType','SourceReference','TargetTable','TargetRecordHint','ChangeType','ProposedSummary','ProposedDetails','Reason','Confidence','Risk','Status','ReviewerNotes')
        Rows = @()
    },
    @{
        Name = 'PromptQueue'
        Sheet = 'PromptQueue'
        Columns = @('PromptID','CreatedDateTime','PromptType','SourceReference','PromptText','ResponseJSON','Status','ReviewerNotes')
        Rows = @()
    },
    @{
        Name = 'SourceDocs'
        Sheet = 'SourceDocs'
        Columns = @('DocumentID','DocumentName','DocumentType','OneDrivePath','Summary','ProcessingStatus','CopilotPromptID','Notes')
        Rows = @()
    }
)

$resolvedPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path)
$targetDirectory = Split-Path -Parent $resolvedPath
if ($targetDirectory -and -not (Test-Path -LiteralPath $targetDirectory)) {
    New-Item -ItemType Directory -Path $targetDirectory | Out-Null
}

if (Test-Path -LiteralPath $resolvedPath) {
    if (-not $Force) {
        throw "File already exists: $resolvedPath. Pass -Force to overwrite."
    }
    Remove-Item -LiteralPath $resolvedPath -Force
}

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$fileStream = [System.IO.File]::Open($resolvedPath, [System.IO.FileMode]::CreateNew, [System.IO.FileAccess]::Write)
$zip = $null
try {
    $zip = [System.IO.Compression.ZipArchive]::new($fileStream, [System.IO.Compression.ZipArchiveMode]::Create)

    $contentTypeOverrides = New-Object System.Collections.Generic.List[string]
    $contentTypeOverrides.Add('<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>')
    $contentTypeOverrides.Add('<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>')
    $contentTypeOverrides.Add('<Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>')
    $contentTypeOverrides.Add('<Override PartName="/docProps/app.xml" ContentType="application/vnd.openxmlformats-officedocument.extended-properties+xml"/>')
    for ($i = 0; $i -lt $tables.Count; $i++) {
        $sheetId = $i + 1
        $contentTypeOverrides.Add("<Override PartName=""/xl/worksheets/sheet$sheetId.xml"" ContentType=""application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml""/>")
        $contentTypeOverrides.Add("<Override PartName=""/xl/tables/table$sheetId.xml"" ContentType=""application/vnd.openxmlformats-officedocument.spreadsheetml.table+xml""/>")
    }

    Add-ZipEntry -Zip $zip -EntryName '[Content_Types].xml' -Content @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  $($contentTypeOverrides -join "`n  ")
</Types>
"@

    Add-ZipEntry -Zip $zip -EntryName '_rels/.rels' -Content @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>
  <Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/>
  <Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/extended-properties" Target="docProps/app.xml"/>
</Relationships>
"@

    $nowIso = (Get-Date).ToUniversalTime().ToString('s') + 'Z'
    Add-ZipEntry -Zip $zip -EntryName 'docProps/core.xml' -Content @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties" xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:dcterms="http://purl.org/dc/terms/" xmlns:dcmitype="http://purl.org/dc/dcmitype/" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">
  <dc:title>EmailMemory</dc:title>
  <dc:subject>No-admin Microsoft 365 email memory workbook</dc:subject>
  <dc:creator>New-EmailMemoryWorkbook.ps1</dc:creator>
  <cp:lastModifiedBy>New-EmailMemoryWorkbook.ps1</cp:lastModifiedBy>
  <dcterms:created xsi:type="dcterms:W3CDTF">$nowIso</dcterms:created>
  <dcterms:modified xsi:type="dcterms:W3CDTF">$nowIso</dcterms:modified>
</cp:coreProperties>
"@

    Add-ZipEntry -Zip $zip -EntryName 'docProps/app.xml' -Content @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Properties xmlns="http://schemas.openxmlformats.org/officeDocument/2006/extended-properties" xmlns:vt="http://schemas.openxmlformats.org/officeDocument/2006/docPropsVTypes">
  <Application>Microsoft Excel</Application>
  <DocSecurity>0</DocSecurity>
  <ScaleCrop>false</ScaleCrop>
  <HeadingPairs>
    <vt:vector size="2" baseType="variant">
      <vt:variant><vt:lpstr>Worksheets</vt:lpstr></vt:variant>
      <vt:variant><vt:i4>$($tables.Count)</vt:i4></vt:variant>
    </vt:vector>
  </HeadingPairs>
  <TitlesOfParts>
    <vt:vector size="$($tables.Count)" baseType="lpstr">
      $(($tables | ForEach-Object { '<vt:lpstr>' + (ConvertTo-XmlText $_.Sheet) + '</vt:lpstr>' }) -join "`n      ")
    </vt:vector>
  </TitlesOfParts>
  <Company></Company>
  <LinksUpToDate>false</LinksUpToDate>
  <SharedDoc>false</SharedDoc>
  <HyperlinksChanged>false</HyperlinksChanged>
  <AppVersion>16.0300</AppVersion>
</Properties>
"@

    $sheetXml = New-Object System.Collections.Generic.List[string]
    $workbookRels = New-Object System.Collections.Generic.List[string]
    $workbookRels.Add('<Relationship Id="rIdStyles" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>')

    for ($i = 0; $i -lt $tables.Count; $i++) {
        $sheetId = $i + 1
        $sheetName = ConvertTo-XmlText $tables[$i].Sheet
        $sheetXml.Add("<sheet name=""$sheetName"" sheetId=""$sheetId"" r:id=""rId$sheetId""/>")
        $workbookRels.Add("<Relationship Id=""rId$sheetId"" Type=""http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet"" Target=""worksheets/sheet$sheetId.xml""/>")
    }

    Add-ZipEntry -Zip $zip -EntryName 'xl/workbook.xml' -Content @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
  <bookViews>
    <workbookView activeTab="0"/>
  </bookViews>
  <sheets>
    $($sheetXml -join "`n    ")
  </sheets>
</workbook>
"@

    Add-ZipEntry -Zip $zip -EntryName 'xl/_rels/workbook.xml.rels' -Content @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  $($workbookRels -join "`n  ")
</Relationships>
"@

    Add-ZipEntry -Zip $zip -EntryName 'xl/styles.xml' -Content @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <fonts count="1"><font><sz val="11"/><color theme="1"/><name val="Calibri"/><family val="2"/><scheme val="minor"/></font></fonts>
  <fills count="2"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill></fills>
  <borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>
  <cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>
  <cellXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/></cellXfs>
  <cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>
  <dxfs count="0"/>
  <tableStyles count="0" defaultTableStyle="TableStyleMedium2" defaultPivotStyle="PivotStyleLight16"/>
</styleSheet>
"@

    for ($i = 0; $i -lt $tables.Count; $i++) {
        $sheetId = $i + 1
        Add-ZipEntry -Zip $zip -EntryName "xl/worksheets/sheet$sheetId.xml" -Content (New-WorksheetXml -Table $tables[$i] -TableId $sheetId)
        Add-ZipEntry -Zip $zip -EntryName "xl/worksheets/_rels/sheet$sheetId.xml.rels" -Content @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/table" Target="../tables/table$sheetId.xml"/>
</Relationships>
"@
        Add-ZipEntry -Zip $zip -EntryName "xl/tables/table$sheetId.xml" -Content (New-TableXml -Table $tables[$i] -TableId $sheetId)
    }
}
finally {
    if ($null -ne $zip) {
        $zip.Dispose()
    }
    $fileStream.Dispose()
}

Write-Host "Created $resolvedPath"
