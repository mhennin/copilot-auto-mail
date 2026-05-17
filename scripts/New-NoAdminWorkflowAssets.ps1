<#
.SYNOPSIS
Creates local setup assets for the no-admin Power Automate and Copilot Studio build.

.DESCRIPTION
Microsoft does not provide a stable, documented, no-admin PowerShell command that creates
arbitrary non-solution cloud flows with user Outlook/Excel/OneDrive connections already bound.

This script generates:
- Power Automate workflow specs as JSON.
- Power Automate Copilot prompts for building each flow in the maker portal.
- A consolidated manual build guide.
- Copilot Studio instructions and manual setup notes, if the tenant allows agent creation.

The generated assets are intentionally not labeled as importable flow packages.
#>
[CmdletBinding()]
param(
    [Parameter()]
    [string]$OutputRoot = (Get-Location).Path
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function New-Directory {
    param([Parameter(Mandatory)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path)) {
        New-Item -ItemType Directory -Path $Path | Out-Null
    }
}

function Write-Utf8File {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Content
    )

    $directory = Split-Path -Parent $Path
    if ($directory) {
        New-Directory -Path $directory
    }

    [System.IO.File]::WriteAllText($Path, $Content, [System.Text.UTF8Encoding]::new($false))
}

$outputRootResolved = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputRoot)
$paRoot = Join-Path $outputRootResolved 'power-automate'
$specRoot = Join-Path $paRoot 'flow-specs'
$promptRoot = Join-Path $paRoot 'copilot-prompts'
$csRoot = Join-Path $outputRootResolved 'copilot-studio'

New-Directory -Path $specRoot
New-Directory -Path $promptRoot
New-Directory -Path $csRoot

$flowSpecs = @(
    [ordered]@{
        id = 'NA00'
        name = 'NA00 - Refresh Memory Brief (Manual)'
        supportedImportMode = 'Manual or Power Automate Copilot assisted build. Not a generated import package.'
        trigger = 'Manual trigger. A cloud flow has one trigger; create NA00S separately for the scheduled copy.'
        connectors = @('Excel Online (Business)', 'OneDrive for Business')
        inputs = @('OneDrive folder /EmailCopilotPOC', 'EmailMemory.xlsx')
        actions = @(
            'List rows present in Config, ProfileMemory, ProjectMemory, PersonMemory, VoiceRules, and RoutingRules.',
            'Filter active rows: Status equals Active for memory tables, Enabled equals true for RoutingRules.',
            'Compose a plain text Email Memory Brief with profile, projects, people, voice rules, and routing rules.',
            'Create or update /EmailCopilotPOC/MemoryBrief.txt in OneDrive for Business.',
            'Do not call any external AI service.'
        )
        outputs = @('/EmailCopilotPOC/MemoryBrief.txt')
        safety = @('Read-only against memory tables.', 'Overwrites only MemoryBrief.txt or creates a dated snapshot if update by path is unavailable.')
    },
    [ordered]@{
        id = 'NA00S'
        name = 'NA00S - Refresh Memory Brief (Scheduled)'
        supportedImportMode = 'Manual or Power Automate Copilot assisted build. Not a generated import package.'
        trigger = 'Scheduled recurrence daily at 07:30 local time.'
        connectors = @('Excel Online (Business)', 'OneDrive for Business')
        inputs = @('OneDrive folder /EmailCopilotPOC', 'EmailMemory.xlsx')
        actions = @(
            'Use the same actions as NA00.',
            'List rows present in Config, ProfileMemory, ProjectMemory, PersonMemory, VoiceRules, and RoutingRules.',
            'Filter active rows: Status equals Active for memory tables, Enabled equals true for RoutingRules.',
            'Compose a plain text Email Memory Brief with profile, projects, people, voice rules, and routing rules.',
            'Create or update /EmailCopilotPOC/MemoryBrief.txt in OneDrive for Business.'
        )
        outputs = @('/EmailCopilotPOC/MemoryBrief.txt')
        safety = @('Read-only against memory tables.', 'Scheduled copy only. Keep NA00 manual for testing.')
    },
    [ordered]@{
        id = 'NA01'
        name = 'NA01 - Queue Bootstrap Documents'
        supportedImportMode = 'Manual or Power Automate Copilot assisted build. Not a generated import package.'
        trigger = 'OneDrive for Business: When a file is created in /EmailCopilotPOC/BootstrapDocs.'
        connectors = @('OneDrive for Business', 'Excel Online (Business)')
        inputs = @('/EmailCopilotPOC/BootstrapDocs', 'EmailMemory.xlsx tables SourceDocs and PromptQueue')
        actions = @(
            'When a new file is created, add a SourceDocs row with DocumentID, DocumentName, DocumentType, OneDrivePath, ProcessingStatus=New.',
            'Add a PromptQueue row with PromptType=Bootstrap Document, SourceReference pointing to the file, and the bootstrap prompt text.',
            'Do not extract document text automatically in the no-admin base build.',
            'Do not update ProfileMemory, ProjectMemory, PersonMemory, or VoiceRules automatically.'
        )
        outputs = @('SourceDocs row', 'PromptQueue row')
        safety = @('Human must run Copilot manually and paste reviewed output.', 'No automatic memory mutation.')
    },
    [ordered]@{
        id = 'NA02'
        name = 'NA02 - Queue Email History Review'
        supportedImportMode = 'Manual or Power Automate Copilot assisted build. Not a generated import package.'
        trigger = 'Manual trigger.'
        connectors = @('Office 365 Outlook', 'Excel Online (Business)', 'OneDrive for Business')
        inputs = @('Config BootstrapHistoryDays', 'Config MaxEmailsPerRun')
        actions = @(
            'Get recent Sent Items with Office 365 Outlook Get emails (V3).',
            'Get recent Inbox messages with Office 365 Outlook Get emails (V3).',
            'Append metadata and body previews to EmailDecisionLog.',
            'Create small prompt packet text files in /EmailCopilotPOC/PromptPackets.',
            'Add PromptQueue rows with PromptType=Email History Learning.'
        )
        outputs = @('EmailDecisionLog rows', 'Prompt packet text files', 'PromptQueue rows')
        safety = @('Use small batches.', 'Store previews and metadata, not full message bodies.', 'No email moves or drafts.')
    },
    [ordered]@{
        id = 'NA10'
        name = 'NA10 - Incoming Email Triage'
        supportedImportMode = 'Manual or Power Automate Copilot assisted build. Not a generated import package.'
        trigger = 'Office 365 Outlook: When a new email arrives (V3) in Inbox.'
        connectors = @('Office 365 Outlook', 'Excel Online (Business)', 'OneDrive for Business')
        inputs = @('Config', 'RoutingRules', 'Email trigger payload')
        actions = @(
            'Read Config and enabled RoutingRules.',
            'Evaluate deterministic rule matches using sender, sender domain, subject, body preview, recipients, importance, and attachment flags.',
            'Choose the first matching rule ordered by Priority.',
            'Fallback to Bucket=Needs My Judgment and Action=Prompt Queue.',
            'Append an EmailDecisionLog row.',
            'Append a DigestQueue row.',
            'If DryRun=true, stop after logging. Optional category marking may be skipped.',
            'If Action=Categorize, either mark the email using the Office 365 Outlook Send an HTTP request action to Microsoft Graph or skip visible marking and rely on Excel logs.',
            'If Action=Move and AllowFolderMoves=true and score >= MoveConfidenceThreshold, move the message with Move email (V2). Use the folder picker or folder ID rather than typing slash-separated folder paths.',
            'If Action=Prompt Queue, create a prompt packet and add a PromptQueue row.',
            'If Action=Template Draft and AllowTemplateDrafts=true, call NA11.'
        )
        outputs = @('EmailDecisionLog row', 'DigestQueue row', 'Optional category/move/prompt packet')
        safety = @('Never send.', 'Never delete.', 'No semantic moves without explicit rules.', 'Default to Needs My Judgment.')
    },
    [ordered]@{
        id = 'NA11'
        name = 'NA11 - Safe Template Drafts'
        supportedImportMode = 'Manual or Power Automate Copilot assisted build. Not a generated import package.'
        trigger = 'Manual trigger or child-flow style call from NA10 if available.'
        connectors = @('Office 365 Outlook', 'Excel Online (Business)')
        inputs = @('DraftTemplates', 'Email metadata from NA10')
        actions = @(
            'Read the selected active DraftTemplates row.',
            'Create an Outlook draft email to the original sender using Draft an email message.',
            'Subject should be Re: original subject.',
            'Body should include only the safe template and placeholders.',
            'Log DraftCreated=true in EmailDecisionLog where possible.'
        )
        outputs = @('Outlook draft shell')
        safety = @('Never use Reply to email (V3).', 'Never send.', 'Never draft approvals or sensitive topics.')
    },
    [ordered]@{
        id = 'NA20'
        name = 'NA20 - Digest and Control Email'
        supportedImportMode = 'Manual or Power Automate Copilot assisted build. Not a generated import package.'
        trigger = 'Scheduled recurrence at 08:00, 12:00, and 16:00 local time.'
        connectors = @('Excel Online (Business)', 'Office 365 Outlook')
        inputs = @('DigestQueue', 'EmailDecisionLog', 'MemoryProposals', 'PromptQueue')
        actions = @(
            'List DigestQueue rows where IncludedInDigest is not true.',
            'List recent EmailDecisionLog rows.',
            'List MemoryProposals where Status is Pending Review or Needs More Info.',
            'List PromptQueue rows where Status is New or Pending.',
            'Compose an HTML control email with Action Needed, Important To Read, Digest, Memory Work, and System Health.',
            'Send the digest email to yourself.',
            'Mark included DigestQueue rows with IncludedInDigest=true and DigestSentDateTime.'
        )
        outputs = @('Digest/control email', 'Updated DigestQueue rows')
        safety = @('No folder moves.', 'No drafts.', 'No memory mutation except digest status fields.')
    },
    [ordered]@{
        id = 'NA30'
        name = 'NA30 - Memory Proposal Review Helper'
        supportedImportMode = 'Manual or Power Automate Copilot assisted build. Not a generated import package.'
        trigger = 'Manual trigger.'
        connectors = @('Excel Online (Business)')
        inputs = @('MemoryProposals')
        actions = @(
            'List MemoryProposals where Status=Accepted.',
            'Send yourself a review email listing accepted proposals and target tables.',
            'Optionally, if Office Scripts is available, call a script that copies accepted proposals to target memory tables.',
            'Otherwise leave application of proposals as a manual workbook edit.'
        )
        outputs = @('Review email', 'Optional workbook updates if Office Scripts is enabled')
        safety = @('Base build does not auto-apply proposals.', 'No deletion.')
    }
)

foreach ($spec in $flowSpecs) {
    $json = $spec | ConvertTo-Json -Depth 8
    Write-Utf8File -Path (Join-Path $specRoot "$($spec.id).json") -Content ($json + [Environment]::NewLine)
}

$promptNA00 = @'
Create a Power Automate instant cloud flow named "NA00 - Refresh Memory Brief (Manual)".

Use only standard connectors:
- Excel Online (Business)
- OneDrive for Business

Trigger:
- Manually trigger a flow.
- Do not add a recurrence trigger to this same flow. A cloud flow has one trigger. Use NA00S for the scheduled copy.

Files:
- OneDrive for Business folder: /EmailCopilotPOC
- Workbook: /EmailCopilotPOC/EmailMemory.xlsx

Steps:
1. List rows present in these Excel tables: Config, ProfileMemory, ProjectMemory, PersonMemory, VoiceRules, RoutingRules.
2. Filter memory rows where Status equals Active.
3. Filter RoutingRules where Enabled equals true.
4. Compose a plain text MemoryBrief.txt with these sections:
   # Email Memory Brief
   Generated: current time
   ## User Profile
   ## Active Projects
   ## People
   ## Voice Rules
   ## Routing Rules
5. Create or update /EmailCopilotPOC/MemoryBrief.txt in OneDrive for Business.

Safety:
- Do not call AI.
- Do not modify any workbook table rows.
- If update-file-by-path is unavailable, create a dated snapshot in /EmailCopilotPOC/Exports and include the latest filename in the flow run details.
'@

$promptNA00S = @'
Create a Power Automate scheduled cloud flow named "NA00S - Refresh Memory Brief (Scheduled)".

Use only standard connectors:
- Excel Online (Business)
- OneDrive for Business

Trigger:
- Recurrence.
- Run daily at 07:30 local time.

Files:
- OneDrive for Business folder: /EmailCopilotPOC
- Workbook: /EmailCopilotPOC/EmailMemory.xlsx

Steps:
1. Use the same actions as "NA00 - Refresh Memory Brief (Manual)".
2. List rows present in these Excel tables: Config, ProfileMemory, ProjectMemory, PersonMemory, VoiceRules, RoutingRules.
3. Filter memory rows where Status equals Active.
4. Filter RoutingRules where Enabled equals true.
5. Compose a plain text MemoryBrief.txt with these sections:
   # Email Memory Brief
   Generated: current time
   ## User Profile
   ## Active Projects
   ## People
   ## Voice Rules
   ## Routing Rules
6. Create or update /EmailCopilotPOC/MemoryBrief.txt in OneDrive for Business.

Safety:
- Do not call AI.
- Do not modify any workbook table rows.
- Keep the manual NA00 flow for testing; this scheduled flow is only the daily refresh copy.
'@

$promptNA01 = @'
Create a Power Automate cloud flow named "NA01 - Queue Bootstrap Documents".

Use only standard connectors:
- OneDrive for Business
- Excel Online (Business)

Trigger:
- OneDrive for Business: When a file is created in /EmailCopilotPOC/BootstrapDocs.

Files:
- Workbook: /EmailCopilotPOC/EmailMemory.xlsx

Steps:
1. Add a row to table SourceDocs:
   - DocumentID = guid()
   - DocumentName = file name
   - DocumentType = Other
   - OneDrivePath = file path
   - Summary = blank
   - ProcessingStatus = New
   - CopilotPromptID = generated prompt id
   - Notes = blank
2. Add a row to table PromptQueue:
   - PromptID = guid()
   - CreatedDateTime = utcNow()
   - PromptType = Bootstrap Document
   - SourceReference = OneDrive file path
   - PromptText = a prompt telling me to review the document with Microsoft 365 Copilot and return JSON memory rows
   - ResponseJSON = blank
   - Status = New
   - ReviewerNotes = blank

Safety:
- Do not extract or store full document text.
- Do not update memory tables automatically.
- This flow only queues human review.
'@

$promptNA02 = @'
Create a Power Automate cloud flow named "NA02 - Queue Email History Review".

Use only standard connectors:
- Office 365 Outlook
- Excel Online (Business)
- OneDrive for Business

Trigger:
- Manual trigger.

Files:
- Workbook: /EmailCopilotPOC/EmailMemory.xlsx
- Prompt packet folder: /EmailCopilotPOC/PromptPackets

Steps:
1. Read Config rows for BootstrapHistoryDays and MaxEmailsPerRun.
2. Get recent emails from Sent Items using Office 365 Outlook Get emails (V3), limited by MaxEmailsPerRun.
3. Get recent emails from Inbox using Office 365 Outlook Get emails (V3), limited by MaxEmailsPerRun.
4. For each email, append one row to EmailDecisionLog with metadata:
   - DecisionID = guid()
   - ReceivedDateTime or sent time
   - MessageID
   - ConversationID if available
   - InternetMessageID if available
   - From
   - To
   - Subject
   - BodyPreview only
   - MatchedRuleIDs = blank
   - Bucket = Prompt Queue
   - Confidence = blank
   - ActionTaken = Logged
   - ReviewStatus = New
5. Create small text prompt packet files in /EmailCopilotPOC/PromptPackets for sent-mail learning and received-mail learning.
6. Add PromptQueue rows pointing to those packet files.

Safety:
- Do not move, categorize, draft, send, or delete email.
- Store body preview and metadata only, not full bodies.
- Keep batches small.
'@

$promptNA10 = @'
Create a Power Automate cloud flow named "NA10 - Incoming Email Triage".

Use only standard connectors:
- Office 365 Outlook
- Excel Online (Business)
- OneDrive for Business

Trigger:
- Office 365 Outlook: When a new email arrives (V3) in Inbox.

Files:
- Workbook: /EmailCopilotPOC/EmailMemory.xlsx
- Prompt packet folder: /EmailCopilotPOC/PromptPackets

Core behavior:
1. Read all Config rows.
2. Read all RoutingRules where Enabled equals true.
3. Evaluate deterministic rule matches against the incoming message:
   - SenderContains
   - SenderDomainContains
   - SubjectContains
   - BodyPreviewContains
   - RecipientPattern
   - Importance
   - HasAttachments
4. Use first matching rule ordered by Priority. If no rule matches, fallback:
   - Bucket = Needs My Judgment
   - Action = Prompt Queue
   - Category = AI: Prompt Queue
   - Confidence = 0.50
5. Append EmailDecisionLog row with DecisionID=guid(), message metadata, matched rule IDs, bucket, confidence, action, target folder, category, prompt packet path, and ReviewStatus=New.
6. Append DigestQueue row with DigestID=guid(), CreatedDateTime=utcNow(), message metadata, bucket, summary from body preview, IncludedInDigest=false.
7. If Config DryRun is true, stop after logging. Optional visible Outlook category marking can be skipped.
8. If Action is Categorize and DryRun is false, either:
   - Use Office 365 Outlook "Send an HTTP request" to Microsoft Graph to PATCH the message categories, or
   - Skip visible category marking and rely on the EmailDecisionLog row.
9. If Action is Move and AllowFolderMoves is true and score >= MoveConfidenceThreshold, move the email with Office 365 Outlook "Move email (V2)".
   - Use the folder picker when configuring known target folders.
   - Do not type slash-separated folder paths into the connector if the picker or folder ID is available.
10. If Action is Prompt Queue, create a text file in /EmailCopilotPOC/PromptPackets with the email metadata/body preview and a Copilot review prompt, then add a PromptQueue row.
11. If Action is Template Draft and AllowTemplateDrafts is true, call "NA11 - Safe Template Drafts" or create the draft shell inline.

Safety:
- Never send email.
- Never delete email.
- Never move a message unless a specific rule matched and AllowFolderMoves is true.
- If uncertain, use Needs My Judgment or Prompt Queue.
- Do not use AI in this base no-admin flow.
'@

$promptNA11 = @'
Create a Power Automate cloud flow named "NA11 - Safe Template Drafts".

Use only standard connectors:
- Office 365 Outlook
- Excel Online (Business)

Trigger:
- Manual trigger with inputs for original sender, original subject, original message id, draft template id, and decision id.

Files:
- Workbook: /EmailCopilotPOC/EmailMemory.xlsx

Steps:
1. Read DraftTemplates from EmailMemory.xlsx.
2. Select the active template matching the input DraftTemplateID.
3. Create an Outlook draft email message:
   - To = original sender
   - Subject = Re: original subject
   - Body = template body plus visible placeholders if needed
4. Update the matching EmailDecisionLog row if possible:
   - DraftCreated = true
   - ActionTaken = Template Draft
   - Notes = Draft shell created for human review

Safety:
- Do not use Reply to email (V3), because that can send mail.
- Do not send automatically.
- Do not create template drafts for approvals, legal, HR, security, compensation, performance, confidential, or customer escalation content.
- Do not promise dates, owners, or decisions.
'@

$promptNA20 = @'
Create a Power Automate cloud flow named "NA20 - Digest and Control Email".

Use only standard connectors:
- Excel Online (Business)
- Office 365 Outlook

Trigger:
- Scheduled recurrence at 08:00, 12:00, and 16:00 local time. If the designer only supports one recurrence, create three copies or use one recurrence plus a condition.

Files:
- Workbook: /EmailCopilotPOC/EmailMemory.xlsx

Steps:
1. List DigestQueue rows where IncludedInDigest is not true.
2. List recent EmailDecisionLog rows since the last digest if practical; otherwise include rows where ReviewStatus is New.
3. List MemoryProposals where Status is Pending Review or Needs More Info.
4. List PromptQueue rows where Status is New or Pending.
5. Compose an HTML email with sections:
   - Action Needed
   - Important To Read
   - Digest
   - Memory Work
   - System Health
6. Send the email to me using Office 365 Outlook Send an email (V2).
7. Mark included DigestQueue rows:
   - IncludedInDigest = true
   - DigestSentDateTime = utcNow()

Safety:
- Do not move mail.
- Do not create drafts.
- Do not mutate memory tables except digest sent flags.
'@

$promptNA30 = @'
Create a Power Automate cloud flow named "NA30 - Memory Proposal Review Helper".

Use only standard connectors:
- Excel Online (Business)
- Office 365 Outlook

Trigger:
- Manual trigger.

Files:
- Workbook: /EmailCopilotPOC/EmailMemory.xlsx

Steps:
1. List MemoryProposals where Status equals Accepted.
2. Compose a review email listing:
   - ProposalID
   - TargetTable
   - TargetRecordHint
   - ChangeType
   - ProposedSummary
   - ProposedDetails
   - Risk
3. Send the review email to me.
4. Do not automatically write accepted proposals into the target memory table unless an Office Script is added later.

Safety:
- Base build is notification-only.
- Do not delete proposal rows.
- Do not overwrite memory records.
'@

$prompts = @{
    'NA00' = $promptNA00
    'NA00S' = $promptNA00S
    'NA01' = $promptNA01
    'NA02' = $promptNA02
    'NA10' = $promptNA10
    'NA11' = $promptNA11
    'NA20' = $promptNA20
    'NA30' = $promptNA30
}

foreach ($key in $prompts.Keys) {
    Write-Utf8File -Path (Join-Path $promptRoot "$key.txt") -Content ($prompts[$key].Trim() + [Environment]::NewLine)
}

$guideTemplate = @'
# No-Admin Power Automate Build Pack

Generated: {Generated}

This folder contains workflow specs and Power Automate Copilot prompts for the no-admin email triage POC.

Important constraint: Microsoft supports importing non-solution flow packages through the maker portal, but importing requires the destination user to configure connections, complete import setup, and have sufficient maker permissions in the destination environment. Microsoft Power Platform CLI solution import targets Dataverse solutions. This no-admin pack therefore generates build specs and Copilot prompts, not importable flow packages.

## Files

- `flow-specs/*.json`: machine-readable workflow specs.
- `copilot-prompts/*.txt`: prompts to paste into Power Automate Copilot.

## Recommended Order

1. Build `NA00 - Refresh Memory Brief (Manual)`.
2. Test NA00 against the uploaded workbook.
3. Build `NA00S - Refresh Memory Brief (Scheduled)` after NA00 works.
4. Build `NA01 - Queue Bootstrap Documents`.
5. Build `NA02 - Queue Email History Review`.
6. Build `NA10 - Incoming Email Triage` in dry-run mode.
7. Build `NA20 - Digest and Control Email`.
8. Build `NA11 - Safe Template Drafts` only after calibration.
9. Build `NA30 - Memory Proposal Review Helper` if helpful.

## How To Use A Prompt

From the repo root, for example `C:\work\auto-email-dbase`:

```powershell
pwsh -NoProfile -ExecutionPolicy Bypass -File .\scripts\Copy-FlowPrompt.ps1 -FlowId NA00 -OpenMaker
```

From the installed build pack root, for example `...\EmailCopilotPOC\PowerAutomateBuild`:

```powershell
pwsh -NoProfile -ExecutionPolicy Bypass -File .\scripts\Copy-FlowPrompt.ps1 -FlowId NA00 -OpenMaker
```

Then paste into Power Automate Copilot or use the prompt as your build checklist in the designer.

Valid flow IDs are `NA00`, `NA00S`, `NA01`, `NA02`, `NA10`, `NA11`, `NA20`, and `NA30`.

To copy the optional Copilot Studio instructions:

```powershell
pwsh -NoProfile -ExecutionPolicy Bypass -File .\scripts\Copy-CopilotStudioInstructions.ps1 -OpenCopilotStudio
```

## Required User Setup

- Upload `EmailMemory.xlsx` to `/EmailCopilotPOC/EmailMemory.xlsx` in OneDrive for Business.
- Create folders `/EmailCopilotPOC/BootstrapDocs`, `/EmailCopilotPOC/PromptPackets`, and `/EmailCopilotPOC/Exports`.
- Sign into the Office 365 Outlook, Excel Online (Business), and OneDrive for Business connectors as yourself.

## Safety Defaults

- `DryRun=true`
- `AllowFolderMoves=false`
- `AllowTemplateDrafts=false`

Keep those defaults until you have reviewed enough logged decisions.
'@
$guide = $guideTemplate.Replace('{Generated}', (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
Write-Utf8File -Path (Join-Path $paRoot 'POWER_AUTOMATE_NO_ADMIN_BUILD_GUIDE.md') -Content $guide

$copilotInstructions = @'
You are Email Memory Steward for a no-admin Microsoft 365 email triage POC.

Your job:
1. Help the user review email triage decisions.
2. Help convert document and email evidence into concise memory workbook rows.
3. Help draft replies for human review.
4. Help the user identify missing information, uncertainty, and risky assumptions.
5. Never send email, delete email, move email, create hidden rules, or claim an action happened unless the user says it happened.

Knowledge sources:
- EmailMemory.xlsx tables if the user uploads or references the workbook.
- MemoryBrief.txt if the user uploads or references the brief.
- Specific email text or metadata pasted by the user.

Rules:
- Be conservative.
- Prefer human judgment when evidence is missing, sensitive, or conflicting.
- Distinguish explicit facts from inferences.
- Do not invent project status, owners, dates, commitments, approvals, or people's roles.
- Use bracketed placeholders for missing information.
- Treat HR, legal, security, compensation, performance, confidential, and customer-escalation topics as high risk.
- Keep memory updates concise.
- Return structured JSON when asked to produce workbook rows.
- Match the exact Excel table and column names from the workbook.
- Use Status=Pending Review for uncertain memory proposals.
- Use Status=Active only when the user explicitly confirms the fact.
- Do not store full email bodies in memory rows. Summarize durable facts and preserve source references.

No-admin boundary:
- Do not rely on Dataverse.
- Do not rely on SharePoint Lists.
- Do not require tenant admin changes.
- Do not require custom connectors.

Default classification output:
{
  "Bucket": "Needs Reply|Read Later|Drafts to Finish|Needs My Judgment|Digest|Auto-Junk",
  "Confidence": 0.0,
  "RecommendedAction": "Leave|Categorize|Move|Draft Manually|Template Draft",
  "Rationale": "",
  "MemoryProposals": [],
  "QuestionsForUser": [],
  "DraftPromptForOutlookCopilot": ""
}
'@
Write-Utf8File -Path (Join-Path $csRoot 'EmailMemorySteward.instructions.txt') -Content ($copilotInstructions.Trim() + [Environment]::NewLine)

$copilotReadme = @'
# Copilot Studio No-Admin Notes

Copilot Studio agent creation is tenant-policy dependent. In many organizations it requires access to an environment, licensing, and governance settings that a normal user cannot change.

If you can create an agent without admin help:

1. Create an agent named `Email Memory Steward`.
2. Paste `EmailMemorySteward.instructions.txt` into the agent instructions.
3. Add no actions that send, delete, or move email.
4. Use uploaded/reference files such as `EmailMemory.xlsx` and `MemoryBrief.txt` only if your tenant allows it.
5. Keep the agent review-only: it can classify, summarize, propose workbook rows, and draft text for review.
6. Test with one copied prompt packet before using it on real email batches.

If you cannot create an agent:

- Use Microsoft 365 Copilot Chat with `MemoryBrief.txt` and the prompts generated in `power-automate/copilot-prompts`.
- This is still the recommended no-admin baseline.
'@
Write-Utf8File -Path (Join-Path $csRoot 'README.md') -Content ($copilotReadme.Trim() + [Environment]::NewLine)

Write-Host "Created workflow assets under $outputRootResolved"
