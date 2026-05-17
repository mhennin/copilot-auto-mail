# No-Admin Microsoft 365 Email Triage POC Setup

Last reviewed: 2026-05-17

This is a standalone alternative to `SETUP_DB_ADMIN.md` for a user who cannot request or use admin privileges. It avoids Dataverse, custom connectors, Azure app registrations, premium HTTP with Entra ID, SharePoint Lists, tenant DLP changes, and Power Platform admin-center work.

The best no-admin design is a **Personal Knowledge Workbook** stored in OneDrive for Business, plus Outlook folders/categories, Power Automate standard connectors, and Microsoft 365 Copilot as a human-in-the-loop reviewer. This version is less powerful than the Dataverse design, but it is the most maintainable setup a novice user can usually build without administrator help.

## Executive Summary

Use four pieces:

1. **Outlook** for the mailbox, folders, categories, and drafts.
2. **Power Automate cloud flows** using standard connectors:
   - Office 365 Outlook
   - Excel Online (Business)
   - OneDrive for Business
3. **OneDrive for Business** for a personal folder named `EmailCopilotPOC`.
4. **Excel workbook memory** named `EmailMemory.xlsx` as the auditable, editable knowledge base.

No-admin reality check:

- Without Dataverse or an approved runtime AI action, Power Automate cannot reliably perform high-quality semantic reasoning by itself.
- The no-admin POC should therefore use deterministic automation for capture, routing, logging, digesting, and simple template drafts.
- Use Microsoft 365 Copilot manually for the semantic parts: bootstrapping knowledge from documents, reviewing email batches, improving voice rules, and drafting nuanced replies.
- If your tenant already exposes AI Builder `Run a prompt` or Copilot Studio workflow prompt nodes to you without admin changes, you can add the optional runtime AI layer later. Do not make it a dependency for the base POC.

## Start Here

Use this sequence if you are setting this up for the first time:

1. Open PowerShell in this repo folder: `C:\work\auto-email-dbase`.
2. Run the installer:

```powershell
pwsh -NoProfile -ExecutionPolicy Bypass -File .\scripts\Install-NoAdminEmailPoc.ps1 -OpenFolder
```

3. Confirm the installer created an `EmailCopilotPOC` folder. If it is not inside your OneDrive for Business sync folder, move or upload the whole `EmailCopilotPOC` folder to OneDrive for Business before building flows.
4. Open `EmailMemory.xlsx` once in Excel, confirm the sheets and tables appear, then close Excel before testing Power Automate. The Excel connector is more reliable when the workbook is not open during flow runs.
5. Build the flows in this order:
   - `NA00 - Refresh Memory Brief (Manual)`
   - `NA00S - Refresh Memory Brief (Scheduled)`
   - `NA01 - Queue Bootstrap Documents`
   - `NA02 - Queue Email History Review`
   - `NA10 - Incoming Email Triage`
   - `NA20 - Digest and Control Email`
   - `NA11 - Safe Template Drafts`, only after calibration
   - `NA30 - Memory Proposal Review Helper`, optional
6. Keep `DryRun=true`, `AllowFolderMoves=false`, and `AllowTemplateDrafts=false` until you have reviewed logged results.

To copy a Power Automate build prompt:

```powershell
pwsh -NoProfile -ExecutionPolicy Bypass -File .\scripts\Copy-FlowPrompt.ps1 -FlowId NA00 -OpenMaker
```

Power Automate Copilot is optional. If you do not have it, use the copied prompt as a manual checklist in the Power Automate designer.

Valid `FlowId` values are:

- `NA00` - manual memory brief refresh
- `NA00S` - scheduled memory brief refresh
- `NA01` - bootstrap document queue
- `NA02` - email history review queue
- `NA10` - incoming email triage
- `NA11` - safe template drafts
- `NA20` - digest/control email
- `NA30` - memory proposal review helper

## What This Version Can Do

Phase 0 no-admin can:

- Capture incoming email metadata and short body previews into Excel.
- Maintain an editable knowledge workbook for your profile, projects, people, voice rules, routing rules, memory proposals, and decision logs.
- Route only low-risk messages that match explicit rules.
- Queue uncertain messages for review.
- Send scheduled control/digest emails at 08:00, 12:00, and 16:00.
- Create simple draft shells or template-based draft replies for very explicit cases.
- Generate Copilot-ready prompt packets so you can quickly ask Microsoft 365 Copilot to classify batches, propose memory updates, and draft replies.
- Keep a change history through Excel Show Changes and OneDrive version history.

Phase 0 no-admin should **not**:

- Send email automatically.
- Delete email automatically.
- Move mail based on semantic judgment unless an explicit rule matches.
- Auto-update important project/person memory from ambiguous email.
- Depend on Dataverse, SharePoint Lists, app registrations, custom connectors, or admin-created environments.

## Recommended Architecture

The best no-admin architecture is:

- **Excel is the source of truth.**
  - Easy to edit.
  - Easy to audit enough for a personal POC.
  - Works with Power Automate standard connectors.
  - Can be referenced or pasted into Microsoft 365 Copilot prompts.

- **Power Automate is the deterministic workflow engine.**
  - It watches Outlook.
  - It reads rules from Excel.
  - It writes logs and digest rows.
  - It moves or categorizes only when rules are explicit.

- **Microsoft 365 Copilot is the semantic assistant, not the unattended automation engine.**
  - Use Copilot Chat, Copilot in Outlook, and Copilot in OneDrive/Excel manually.
  - Feed it controlled prompt packets created by the flows.
  - Paste its structured results into the `MemoryProposals` table for review.

This keeps the system useful while avoiding the false confidence of a no-admin automation that pretends it can safely infer everything.

## Required User Permissions

You need only ordinary user-level access to:

- Create Outlook folders and categories in your mailbox.
- Create cloud flows in Power Automate, if your tenant allows personal flows.
- Create and edit files in your OneDrive for Business.
- Create and edit an Excel workbook.
- Use Microsoft 365 Copilot, if licensed.

No admin access is required unless your tenant has disabled one of those normal user capabilities. If your organization blocks personal flows, OneDrive, Excel connector use, Outlook connector use, Office Scripts, or Copilot, there is no no-admin workaround.

## Storage Choice

Use:

```text
OneDrive for Business/
  EmailCopilotPOC/
    EmailMemory.xlsx
    MemoryBrief.txt
    BootstrapDocs/
    PromptPackets/
    Exports/
```

`EmailMemory.xlsx` is canonical. `MemoryBrief.txt` is a generated or manually refreshed concise snapshot for Copilot prompts.

This does not use SharePoint Lists or SharePoint sites. OneDrive for Business is Microsoft 365 personal file storage and is supported by standard Power Automate connectors. Some organizations govern OneDrive and SharePoint together; if OneDrive is blocked by policy, this no-admin design cannot be fully automated.

## Outlook Setup

Create these folders:

- `Inbox/_AI Triage/Needs Reply`
- `Inbox/_AI Triage/Read Later`
- `Inbox/_AI Triage/Needs My Judgment`
- `Inbox/_AI Triage/Digest`
- `Inbox/_AI Triage/Auto-Junk`
- `Inbox/_AI Triage/Prompt Queue`

Create these Outlook categories:

- `AI: Needs Reply`
- `AI: Draft Candidate`
- `AI: Read Later`
- `AI: Needs Judgment`
- `AI: Digest`
- `AI: Auto-Junk`
- `AI: Prompt Queue`
- `AI: Rule Matched`
- `AI: Log Only`

Categories are optional in the no-admin build. Some tenants expose easy category marking, and others require using the Office 365 Outlook connector's Microsoft Graph HTTP action. If category marking is awkward or blocked, skip it and rely on the Excel decision log. Do not block the POC on visible categories.

Do not create Outlook rules that move messages before Power Automate sees them. Let the flow classify first.

## Excel Workbook Setup

Create `EmailMemory.xlsx` in `OneDrive for Business/EmailCopilotPOC/`.

Create one worksheet per table below. In each worksheet, select the data range and choose **Format as Table**. Give each table the exact table name shown.

This repo includes a generated default workbook at `EmailMemory.xlsx` and a repeatable workbook generator:

```powershell
pwsh -NoProfile -ExecutionPolicy Bypass -File .\scripts\New-EmailMemoryWorkbook.ps1 -Path .\EmailMemory.xlsx -Force
```

For the closest no-admin push-button setup, run:

```powershell
pwsh -NoProfile -ExecutionPolicy Bypass -File .\scripts\Install-NoAdminEmailPoc.ps1
```

The installer creates an `EmailCopilotPOC` folder, the workbook, `MemoryBrief.txt`, the OneDrive subfolder structure, and a Power Automate build pack. It does not silently create cloud flows because Microsoft does not provide a stable, documented, no-admin PowerShell command that creates arbitrary non-solution cloud flows with your Outlook, Excel, and OneDrive connections already bound. Microsoft's non-solution flow package import path is portal-based and requires import setup, connection binding, and sufficient maker permissions in the destination environment. The generated build pack therefore contains exact workflow specs and prompts that you can paste into Power Automate Copilot or use as manual build checklists.

Validate the workbook any time you edit the generator or suspect a table issue:

```powershell
pwsh -NoProfile -ExecutionPolicy Bypass -File .\scripts\Test-EmailMemoryWorkbook.ps1 -Path .\EmailMemory.xlsx
```

To copy a flow prompt and open Power Automate:

```powershell
pwsh -NoProfile -ExecutionPolicy Bypass -File .\scripts\Copy-FlowPrompt.ps1 -FlowId NA00 -OpenMaker
```

To copy optional Copilot Studio instructions and open Copilot Studio:

```powershell
pwsh -NoProfile -ExecutionPolicy Bypass -File .\scripts\Copy-CopilotStudioInstructions.ps1 -OpenCopilotStudio
```

Important workbook rules:

- Do not rename worksheets, tables, or columns after creating flows.
- Keep each range formatted as an Excel table.
- Keep the workbook in OneDrive for Business when flows run.
- Close the workbook before testing flows that write rows.
- Use `Status` fields instead of deleting rows.
- IDs can be simple unique values such as `PR-001`, `P-001`, or generated `guid()` values.

### Table: `Config`

Columns:

- `SettingName`
- `SettingValue`
- `Description`
- `Status`

Seed rows:

| SettingName | SettingValue | Description | Status |
| --- | --- | --- | --- |
| DryRun | true | If true, log only and do not move or draft. | Active |
| AllowFolderMoves | false | Enable only after log-only calibration. | Active |
| AllowTemplateDrafts | false | Enables simple template drafts only. | Active |
| DigestTimesLocal | 08:00,12:00,16:00 | Digest schedule. | Active |
| BootstrapHistoryDays | 90 | First history scan range. | Active |
| MaxEmailsPerRun | 50 | Keep Excel connector runs small. | Active |
| InternalDomain | example.com | Replace with your company domain. | Active |
| MoveConfidenceThreshold | 0.90 | Deterministic rule confidence required to move. | Active |
| DraftConfidenceThreshold | 0.95 | Deterministic rule confidence required to draft. | Active |

### Table: `ProfileMemory`

Columns:

- `MemoryID`
- `MemoryType`
- `Title`
- `Summary`
- `Details`
- `Confidence`
- `Status`
- `Source`
- `LastReviewed`
- `Unknowns`

Use this for your responsibilities, goals, skills, accomplishments, preferences, boundaries, and work patterns.

### Table: `ProjectMemory`

Columns:

- `ProjectID`
- `ProjectName`
- `Aliases`
- `Summary`
- `Goals`
- `Status`
- `OpenIssues`
- `OpenTodos`
- `People`
- `ResponseGuidance`
- `Sources`
- `Confidence`
- `LastReviewed`
- `Unknowns`

### Table: `PersonMemory`

Columns:

- `PersonID`
- `DisplayName`
- `EmailAddresses`
- `Organization`
- `Role`
- `RelationshipToMe`
- `Projects`
- `InteractionSummary`
- `TonePreferences`
- `ResponseGuidance`
- `Sources`
- `Confidence`
- `LastReviewed`
- `Unknowns`

### Table: `VoiceRules`

Columns:

- `RuleID`
- `RuleType`
- `RuleName`
- `Rule`
- `AppliesTo`
- `Examples`
- `Confidence`
- `Status`
- `Sources`

Examples:

| RuleID | RuleType | RuleName | Rule | AppliesTo | Confidence | Status |
| --- | --- | --- | --- | --- | --- | --- |
| VR-001 | Tone | Concise professional | Prefer concise, direct replies with clear next steps. | All | Medium | Active |
| VR-002 | Structure | Use bullets for multi-part replies | Use short bullets when answering more than one question. | Project replies | Medium | Active |
| VR-003 | Boundary | Do not overcommit | Do not promise dates, decisions, or ownership unless explicitly known. | All | High | Active |

### Table: `RoutingRules`

This table replaces semantic classification with explicit, auditable rules.

Columns:

- `RuleID`
- `RuleName`
- `Priority`
- `Enabled`
- `Bucket`
- `SenderContains`
- `SenderDomainContains`
- `SubjectContains`
- `BodyPreviewContains`
- `RecipientPattern`
- `Importance`
- `HasAttachments`
- `MinimumConfidence`
- `Action`
- `TargetFolder`
- `Category`
- `DraftTemplateID`
- `Notes`

Allowed `Bucket` values:

- `Needs Reply`
- `Read Later`
- `Drafts to Finish`
- `Needs My Judgment`
- `Digest`
- `Auto-Junk`
- `Prompt Queue`

Allowed `Action` values:

- `Log Only`
- `Categorize`
- `Move`
- `Template Draft`
- `Prompt Queue`

Start with conservative rules:

| RuleID | RuleName | Priority | Enabled | Bucket | SenderContains | SubjectContains | MinimumConfidence | Action | TargetFolder | Category |
| --- | ---: | ---: | --- | --- | --- | --- | ---: | --- | --- | --- |
| RR-001 | Direct question to me | 10 | true | Needs My Judgment |  | ? | 0.80 | Categorize |  | AI: Needs Judgment |
| RR-002 | Newsletter digest | 50 | true | Digest | newsletter |  | 0.95 | Log Only | Inbox/_AI Triage/Digest | AI: Digest |
| RR-003 | No reply automated | 60 | true | Auto-Junk | no-reply |  | 0.98 | Log Only | Inbox/_AI Triage/Auto-Junk | AI: Auto-Junk |
| RR-004 | Copilot review candidate | 80 | true | Prompt Queue |  |  | 0.50 | Prompt Queue | Inbox/_AI Triage/Prompt Queue | AI: Prompt Queue |

Keep all move actions disabled during the first calibration period by leaving `AllowFolderMoves=false`.

### Table: `DraftTemplates`

Columns:

- `DraftTemplateID`
- `TemplateName`
- `UseWhen`
- `Body`
- `Risk`
- `Status`

Example:

| DraftTemplateID | TemplateName | UseWhen | Body | Risk | Status |
| --- | --- | --- | --- | --- | --- |
| DT-ACK | Acknowledge and review | A direct request needs acknowledgment, but the final answer requires judgment. | Thanks for sending this. I will review and follow up. | Low | Active |

Only use template drafts for low-risk acknowledgments. Do not use template drafts for decisions, approvals, HR, legal, security, performance, customer escalations, or confidential content.

### Table: `EmailDecisionLog`

Columns:

- `DecisionID`
- `ReceivedDateTime`
- `MessageID`
- `ConversationID`
- `InternetMessageID`
- `From`
- `To`
- `Subject`
- `BodyPreview`
- `MatchedRuleIDs`
- `Bucket`
- `Confidence`
- `ActionTaken`
- `TargetFolder`
- `Category`
- `DraftCreated`
- `PromptPacketPath`
- `ReviewStatus`
- `ReviewerCorrection`
- `Notes`

### Table: `DigestQueue`

Columns:

- `DigestID`
- `CreatedDateTime`
- `MessageID`
- `Sender`
- `Subject`
- `Bucket`
- `Summary`
- `WhyItMatters`
- `SuggestedAction`
- `IncludedInDigest`
- `DigestSentDateTime`

### Table: `MemoryProposals`

Columns:

- `ProposalID`
- `CreatedDateTime`
- `SourceType`
- `SourceReference`
- `TargetTable`
- `TargetRecordHint`
- `ChangeType`
- `ProposedSummary`
- `ProposedDetails`
- `Reason`
- `Confidence`
- `Risk`
- `Status`
- `ReviewerNotes`

Allowed `Status` values:

- `Pending Review`
- `Accepted`
- `Rejected`
- `Needs More Info`
- `Applied Manually`

### Table: `PromptQueue`

Columns:

- `PromptID`
- `CreatedDateTime`
- `PromptType`
- `SourceReference`
- `PromptText`
- `ResponseJSON`
- `Status`
- `ReviewerNotes`

Use this table to store Copilot-ready prompts and the JSON/text response you paste back after reviewing with Copilot.

### Table: `SourceDocs`

Columns:

- `DocumentID`
- `DocumentName`
- `DocumentType`
- `OneDrivePath`
- `Summary`
- `ProcessingStatus`
- `CopilotPromptID`
- `Notes`

## Excel Audit Practices

Use these no-admin audit controls:

- Keep the workbook in OneDrive for Business.
- Use Excel **Show Changes** to review workbook edits.
- Use OneDrive or Excel **Version History** before large manual cleanup.
- Do not let flows overwrite rows destructively. Prefer append-only logs and proposals.
- Use `Status` fields instead of deleting rows.

This is not as strong as Dataverse auditing, but it is practical for a personal no-admin POC.

## Power Automate Build Basics

When adding Excel actions:

- Location: choose **OneDrive for Business**.
- Document Library: choose **OneDrive** if the designer asks.
- File: browse to `/EmailCopilotPOC/EmailMemory.xlsx`; do not type a local `C:\...` path.
- Table: choose the exact table name, such as `Config` or `EmailDecisionLog`.

When adding Outlook folder actions:

- Prefer the folder picker in the Outlook connector.
- Treat workbook values such as `Inbox/_AI Triage/Digest` as friendly labels for humans and logs.
- If the connector asks for a custom folder value, use the folder ID or picker value rather than typing a slash-separated path.

When adding category actions:

- Category marking is optional.
- If Power Automate does not offer a simple category action, skip category marking and keep logging to `EmailDecisionLog`.
- Advanced option: use Office 365 Outlook **Send an HTTP request** to Microsoft Graph to PATCH message categories, if your tenant permits that connector action.

When using Power Automate Copilot:

- Paste one generated prompt at a time.
- After Copilot creates a flow, compare it to the corresponding JSON file in `power-automate/flow-specs`.
- Keep the flow disabled or in dry-run mode until it has been inspected.
- If Copilot chooses a premium, Dataverse, SharePoint List, or custom connector action, replace that action with the standard connector listed in this guide.

## Power Automate Flow NA00: Memory Brief Snapshot

Name: `NA00 - Refresh Memory Brief (Manual)`

Trigger: manual.

Purpose: create a concise text snapshot of the workbook that is easier to paste into Copilot or reference from Copilot Chat.

Connectors:

- Excel Online (Business)
- OneDrive for Business

Actions:

1. List rows from `ProfileMemory` where `Status` is `Active`.
2. List rows from `ProjectMemory` where `Status` is `Active`.
3. List rows from `PersonMemory` where `Status` is `Active`.
4. List rows from `VoiceRules` where `Status` is `Active`.
5. List rows from `RoutingRules` where `Enabled` is `true`.
6. Compose a plain-text brief:

```text
# Email Memory Brief
Generated: {current_time}

## User Profile
{active profile summaries}

## Active Projects
{active project summaries, open issues, todos, people, response guidance}

## People
{people summaries and response guidance}

## Voice Rules
{active voice rules}

## Routing Rules
{enabled routing rules}
```

7. Create or update `MemoryBrief.txt` in `EmailCopilotPOC`.

If updating an existing file is awkward in your tenant, create dated snapshots in `EmailCopilotPOC/Exports/` and keep the latest link in the digest email.

After the manual flow works, create a second flow named `NA00S - Refresh Memory Brief (Scheduled)` with the same actions and a recurrence trigger that runs daily at 07:30. Do not try to put manual and recurrence triggers in the same cloud flow.

## Power Automate Flow NA01: Source Document Bootstrap Queue

Name: `NA01 - Queue Bootstrap Documents`

Trigger: OneDrive for Business `When a file is created` in `EmailCopilotPOC/BootstrapDocs`.

Purpose: log new bootstrap documents and create a Copilot prompt for manual review.

Actions:

1. Add a row to `SourceDocs`.
2. Add a row to `PromptQueue` with Prompt Type `Bootstrap Document`.
3. The prompt should instruct you to open the document, run Copilot manually, and paste the response into `ResponseJSON`.

### Bootstrap Document Copilot Prompt

Use this in Microsoft 365 Copilot Chat with Work mode. Attach or reference the source document and `MemoryBrief.txt` if Copilot can access them. If file reference is unreliable, paste relevant text manually.

```text
You are helping bootstrap my personal email triage knowledge base.

Use the attached or referenced document and my current Email Memory Brief. Extract only durable work knowledge useful for:
- future email classification,
- reply drafting,
- project understanding,
- people/stakeholder understanding,
- my responsibilities, goals, accomplishments, skills, and work preferences.

Rules:
- Do not invent facts.
- Distinguish explicit facts from inferences.
- Use concise summaries.
- Mark stale, ambiguous, conflicting, or missing information as uncertainty.
- Do not include sensitive personal details unless directly relevant to professional email decisions.
- Prefer proposals over direct updates for anything uncertain.

Return a JSON object with:
{
  "profile_memory_rows": [
    {
      "MemoryType": "",
      "Title": "",
      "Summary": "",
      "Details": "",
      "Confidence": "Low|Medium|High",
      "Source": "",
      "Unknowns": ""
    }
  ],
  "project_memory_rows": [
    {
      "ProjectName": "",
      "Aliases": "",
      "Summary": "",
      "Goals": "",
      "Status": "Active|Paused|Completed|Unknown",
      "OpenIssues": "",
      "OpenTodos": "",
      "People": "",
      "ResponseGuidance": "",
      "Sources": "",
      "Confidence": "Low|Medium|High",
      "Unknowns": ""
    }
  ],
  "person_memory_rows": [
    {
      "DisplayName": "",
      "EmailAddresses": "",
      "Organization": "",
      "Role": "",
      "RelationshipToMe": "",
      "Projects": "",
      "InteractionSummary": "",
      "TonePreferences": "",
      "ResponseGuidance": "",
      "Sources": "",
      "Confidence": "Low|Medium|High",
      "Unknowns": ""
    }
  ],
  "voice_rule_rows": [
    {
      "RuleType": "",
      "RuleName": "",
      "Rule": "",
      "AppliesTo": "",
      "Examples": "",
      "Confidence": "Low|Medium|High",
      "Sources": ""
    }
  ],
  "memory_proposals": [
    {
      "TargetTable": "",
      "TargetRecordHint": "",
      "ChangeType": "Create|Update|Clarify|Supersede",
      "ProposedSummary": "",
      "ProposedDetails": "",
      "Reason": "",
      "Confidence": "Low|Medium|High",
      "Risk": "Low|Medium|High"
    }
  ],
  "questions_for_me": [
    {
      "Question": "",
      "WhyItMatters": ""
    }
  ]
}
```

After Copilot responds:

1. Paste rows you trust into the relevant memory tables.
2. Paste uncertain items into `MemoryProposals`.
3. Run `NA00 - Refresh Memory Brief (Manual)`.

## Power Automate Flow NA02: Email History Bootstrap Queue

Name: `NA02 - Queue Email History Review`

Trigger: manual.

Purpose: sample recent Sent Items and Inbox messages, log metadata, and create Copilot prompt packets for manual semantic learning.

Connectors:

- Office 365 Outlook
- Excel Online (Business)
- OneDrive for Business

Actions:

1. Read `BootstrapHistoryDays` and `MaxEmailsPerRun` from `Config`.
2. Use Office 365 Outlook `Get emails (V3)` for Sent Items.
3. Use Office 365 Outlook `Get emails (V3)` for Inbox.
4. Process only small batches, such as 25-50 messages per run.
5. For each email, append a row to `EmailDecisionLog` with:
   - date
   - from/to
   - subject
   - body preview
   - conversation ID if available
   - message ID
6. Create a text prompt packet in `PromptPackets/` containing message metadata and previews only.
7. Add a row to `PromptQueue` with Prompt Type `Email History Learning`.

### Sent Mail Learning Prompt

Use this with Copilot Chat after running NA02.

```text
You are learning from my sent email history to improve a no-admin email triage system.

Inputs:
- My Email Memory Brief.
- The sent-email batch below.

Task:
Infer reusable patterns about:
- what I usually reply to,
- what matters to my role,
- my email tone and structure,
- projects I appear to be involved in,
- people I work with and how I interact with them.

Rules:
- Sent mail is strong evidence of my voice.
- Sent mail is only moderate evidence of project facts unless I explicitly stated the fact.
- Do not treat polite language as a commitment unless I clearly committed to an owner, date, decision, or action.
- Do not store full email text.
- Prefer concise rules and memory proposals.
- Mark uncertain inferences as proposals.

Return JSON with:
{
  "voice_rule_rows": [],
  "profile_memory_rows": [],
  "project_memory_rows": [],
  "person_memory_rows": [],
  "routing_rule_suggestions": [
    {
      "RuleName": "",
      "Bucket": "",
      "Criteria": "",
      "Action": "Log Only|Categorize|Move|Prompt Queue",
      "MinimumConfidence": 0.0,
      "Risk": "Low|Medium|High",
      "Reason": ""
    }
  ],
  "memory_proposals": [],
  "questions_for_me": []
}
```

### Received Mail Learning Prompt

```text
You are learning from my received email history to improve a no-admin email triage system.

Inputs:
- My Email Memory Brief.
- The received-email batch below.

Task:
Extract reusable project, people, routing, issue, and todo knowledge.

Rules:
- Do not assume I agreed with anything just because I received it.
- Do not infer personality traits beyond communication preferences supported by repeated interactions.
- HR, legal, security, performance, confidential, customer escalation, and high-impact decision topics must become review proposals.
- Prefer concise current-state summaries.
- Create routing-rule suggestions only when the pattern is explicit and low-risk.

Return JSON with:
{
  "project_memory_rows": [],
  "person_memory_rows": [],
  "important_issues_or_todos": [],
  "routing_rule_suggestions": [],
  "memory_proposals": [],
  "questions_for_me": []
}
```

## Power Automate Flow NA10: Incoming Email Triage

Name: `NA10 - Incoming Email Triage`

Trigger: Office 365 Outlook `When a new email arrives (V3)`.

Purpose: apply explicit rules, log the decision, queue uncertain messages, and optionally move only very safe messages.

Connectors:

- Office 365 Outlook
- Excel Online (Business)
- OneDrive for Business

Actions:

1. Read `Config`.
2. Read enabled `RoutingRules`, ordered by `Priority`.
3. Get email details from the trigger.
4. Evaluate deterministic matches:
   - `SenderContains`
   - `SenderDomainContains`
   - `SubjectContains`
   - `BodyPreviewContains`
   - `RecipientPattern`
   - `Importance`
   - `HasAttachments`
5. Choose the first matching enabled rule.
6. If no explicit rule matches, use fallback:
   - Bucket: `Needs My Judgment`
   - Action: `Prompt Queue`
   - Category: `AI: Prompt Queue`
7. Append row to `EmailDecisionLog`.
8. Add row to `DigestQueue`.
9. If `DryRun=true`, stop after logging. Optional visible category marking can be skipped.
10. If `Action=Categorize`, either mark the message using an allowed Outlook/Graph category action or skip visible marking and rely on the Excel log.
11. If `Action=Move` and `AllowFolderMoves=true` and confidence is above threshold, move the email using the Outlook connector folder picker or folder ID.
12. If `Action=Prompt Queue`, create a prompt packet in `PromptPackets/` and optionally move/categorize to `Prompt Queue`.
13. If `Action=Template Draft` and `AllowTemplateDrafts=true`, create only a safe template draft.

Important: this flow intentionally defaults to human judgment. That is the right behavior without a runtime AI classifier.

### Deterministic Rule Scoring

Use a simple score:

- Sender exact or domain match: +0.35
- Subject keyword match: +0.25
- Body preview keyword match: +0.20
- Recipient pattern match: +0.10
- Importance match: +0.05
- Attachment condition match: +0.05

Cap score at 1.0.

Only move messages with score greater than or equal to `MoveConfidenceThreshold`.

For a novice build, implement moves with explicit conditions per bucket instead of trying to dynamically resolve every folder path from Excel. Example: if bucket equals `Digest`, use the connector's folder picker to move to `Inbox/_AI Triage/Digest`. This is less elegant but much harder to misconfigure.

### Incoming Email Copilot Review Prompt

For messages queued to `Prompt Queue`, use this prompt with Microsoft 365 Copilot:

```text
You are reviewing one incoming email for my no-admin Outlook triage system.

Use:
- my Email Memory Brief,
- the email metadata and body preview below,
- any directly referenced project/person records I include.

Classify into exactly one bucket:
- Needs Reply
- Read Later
- Drafts to Finish
- Needs My Judgment
- Digest
- Auto-Junk

Rules:
- Prefer Needs My Judgment when uncertain.
- Use Needs Reply only if there is an explicit ask, decision request, approval request, blocker, scheduling request, or strong pattern that I normally reply.
- Use Read Later when the content is important but likely does not need a reply.
- Use Digest for low-risk FYI, newsletters, broad announcements, and routine updates.
- Use Auto-Junk only for very low-value automated/promotional mail.
- HR, legal, security, performance, compensation, confidential, or customer escalation content must be Needs My Judgment.
- Do not infer commitments, deadlines, decisions, or project status unless explicitly supported.

Return:
{
  "Bucket": "",
  "Confidence": 0.0,
  "RecommendedAction": "Leave|Categorize|Move|Draft Manually|Template Draft",
  "TargetFolder": "",
  "Category": "",
  "Rationale": "",
  "ImportantDigestSummary": "",
  "MemoryProposals": [],
  "QuestionsForMe": [],
  "DraftPromptForOutlookCopilot": ""
}
```

Paste the result into the `PromptQueue.ResponseJSON` cell and update `MemoryProposals` if needed.

## Power Automate Flow NA11: Safe Template Drafts

Name: `NA11 - Safe Template Drafts`

Trigger: called from NA10 or manual.

Purpose: create simple Outlook drafts only for explicit low-risk cases.

Preferred no-admin method:

- Use Office 365 Outlook `Draft an email message`.
- Recipient: original sender.
- Subject: `Re: {Subject}`.
- Body: selected `DraftTemplates.Body`, plus placeholders if needed.

More threaded but less universally available method:

- Use the Office 365 Outlook connector action `Send an HTTP request` to call Microsoft Graph `createReply`.
- This uses your Outlook connector connection and does not require an app registration.
- If your tenant blocks this action, use `Draft an email message`.

Do not use `Reply to email (V3)` for drafts. That action replies to the email and can send mail.

Template-draft hard rules:

- Never draft approvals.
- Never draft legal, HR, security, compensation, performance, confidential, or customer-escalation replies.
- Never promise dates, owners, or decisions.
- Never send automatically.

## Power Automate Flow NA20: Digest And Control Email

Name: `NA20 - Digest and Control Email`

Trigger: scheduled at 08:00, 12:00, and 16:00.

Implementation note: if your Recurrence trigger supports multiple hours in advanced options, use one flow. If the designer is confusing, create three copies of the same flow named `NA20 - Digest 0800`, `NA20 - Digest 1200`, and `NA20 - Digest 1600`.

Connectors:

- Excel Online (Business)
- Office 365 Outlook

Actions:

1. Read `DigestQueue` rows where `IncludedInDigest` is not true.
2. Read recent `EmailDecisionLog` rows.
3. Read pending `MemoryProposals`.
4. Read open `PromptQueue` rows.
5. Compose an HTML email to yourself.
6. Send with Office 365 Outlook `Send an email (V2)`.
7. Mark digest rows as included.

Email sections:

```text
Action Needed
- Needs My Judgment messages
- Prompt Queue items
- Draft candidates

Important To Read
- Read Later
- Important project updates

Digest
- Low-risk summaries

Memory Work
- Pending memory proposals
- New Copilot prompt packets

System Health
- Messages processed
- Moved
- Categorized
- Draft shells created
- Errors
```

## Power Automate Flow NA30: Memory Proposal Review

Name: `NA30 - Memory Proposal Review Helper`

Trigger: manual.

Purpose: make it easier to apply accepted proposals without Dataverse.

Base no-admin version:

- You manually copy accepted proposal details into the correct memory table.
- Set `MemoryProposals.Status` to `Applied Manually`.
- Run `NA00 - Refresh Memory Brief (Manual)`.

Optional version if Office Scripts is available:

- Create an Office Script that reads `MemoryProposals` where `Status=Accepted`.
- It appends rows to the target table.
- It marks proposals `Applied Manually`.

Office Scripts availability is tenant-dependent. Do not depend on it for the base POC.

## Optional Runtime AI Layer

If, and only if, your Power Automate environment already lets you use AI prompts without admin help:

- Add `Run a prompt` after NA10 builds the knowledge packet.
- Use the same classification prompt from `SETUP_DB_ADMIN.md`.
- Write model output to `EmailDecisionLog`, `DigestQueue`, and `MemoryProposals`.
- Keep `AllowFolderMoves=false` until calibrated.

Do not spend time fighting this if the action asks for Dataverse setup, AI Builder credits, environment-maker permissions, or admin approval. The no-admin architecture is designed to work without it.

## Microsoft 365 Copilot Drafting Workflow

For high-quality replies without runtime AI:

1. Open the queued email in Outlook.
2. Open `MemoryBrief.txt` or `EmailMemory.xlsx`.
3. Start Copilot in Outlook.
4. Use this prompt:

```text
Draft a reply to this email for my review.

Use my Email Memory Brief and the relevant project/person/voice rules below.

Rules:
- Do not send.
- Be concise, professional, and direct.
- Do not invent facts, dates, owners, decisions, or commitments.
- If information is missing, use bracketed placeholders.
- If the email asks for a decision and my position is not explicit, acknowledge and say I will review.
- Preserve a cautious tone for external, sensitive, legal, HR, security, performance, or customer escalation topics.
- Do not include this instruction text in the email.

Relevant memory:
{paste relevant MemoryBrief sections}
```

Then review and edit before sending.

## Weekly Maintenance

Once per week:

- Review `PromptQueue` rows.
- Review `MemoryProposals`.
- Copy accepted facts into `ProfileMemory`, `ProjectMemory`, `PersonMemory`, or `VoiceRules`.
- Mark stale records as inactive instead of deleting.
- Update `RoutingRules` only for patterns you can describe explicitly.
- Run `NA00 - Refresh Memory Brief (Manual)`.
- Review the last 50 `EmailDecisionLog` rows and correct bad rules.

## Calibration Sequence

Use this sequence to stay safe:

1. Week 1: `DryRun=true`, `AllowFolderMoves=false`, `AllowTemplateDrafts=false`.
2. Review at least 50 logged decisions.
3. Add explicit routing rules for obvious low-risk mail.
4. Week 2: set `DryRun=false`, keep `AllowFolderMoves=false`; allow categorization only.
5. Week 3: set `AllowFolderMoves=true` only for high-confidence Digest and Auto-Junk rules.
6. Add Read Later moves only after you trust the rules.
7. Add template drafts only for low-risk acknowledgments.

## Quality Limits Compared With Dataverse Version

No-admin Excel version is good for:

- Personal POC.
- Transparent review.
- Rule-based routing.
- Copilot-assisted bootstrap.
- Safe digesting.
- Low-risk triage.

It is weaker for:

- Fully automatic semantic memory updates.
- Complex relationship modeling.
- Field-level audit.
- Multi-user security.
- Scalable retrieval.
- Robust concurrent writes.
- High-quality unattended drafting.

If this POC proves valuable, the clean upgrade path is the Dataverse architecture in `SETUP_DB_ADMIN.md`.

## Troubleshooting

If Excel connector cannot find a table:

- Confirm the range is formatted as a table.
- Confirm the table name matches exactly.
- Close the workbook before running the flow.
- Avoid renaming columns after building the flow.

If Excel writes are unreliable:

- Keep flows small.
- Avoid parallel loops.
- Add delays between Excel actions.
- Use append-only logs.
- Do not keep the workbook open during heavy flow runs.

If Outlook actions fail:

- Reconnect the Office 365 Outlook connector.
- Confirm the folder path exists.
- Use the folder picker or folder ID for move actions. Do not rely on typing slash-separated folder paths into custom fields.
- Skip category marking if the connector or tenant blocks it.
- Confirm the email was not moved by another rule.
- Turn off folder moves and return to log-only mode.

If Copilot gives weak answers:

- Paste the relevant MemoryBrief sections directly.
- Ask for JSON output.
- Ask it to mark uncertainty.
- Do not ask it to infer missing project status or commitments.
- Keep batches small.

## Source Links

Microsoft documentation used for this no-admin design:

- Power Automate trigger overview: https://learn.microsoft.com/en-us/power-automate/triggers-introduction
- Export and import non-solution flows: https://learn.microsoft.com/en-us/power-automate/export-import-flow-non-solution
- Power Platform CLI solution import reference: https://learn.microsoft.com/en-us/power-platform/developer/cli/reference/solution
- Office 365 Outlook connector reference: https://learn.microsoft.com/en-us/connectors/office365/
- Outlook and Power Automate overview: https://learn.microsoft.com/en-ie/power-automate/email-overview
- Excel Online (Business) connector reference: https://learn.microsoft.com/en-us/connectors/excelonlinebusiness/
- OneDrive for Business connector reference: https://learn.microsoft.com/en-us/connectors/onedriveforbusiness/
- Use Microsoft 365 Copilot with referenced files and Context IQ: https://support.microsoft.com/en-au/topic/refer-to-specific-files-and-more-in-microsoft-365-copilot-272ac2c1-c5f7-49c9-8a42-2a8a87846fa0
- File formats supported by Microsoft 365 Copilot: https://support.microsoft.com/en-us/topic/file-formats-supported-by-microsoft-365-copilot-1afb9a70-2232-4753-85c2-602c422af3a8
- Draft an email with Copilot in Outlook: https://support.microsoft.com/en-au/office/draft-an-email-message-with-copilot-in-outlook-3eb1d053-89b8-491c-8a6e-746015238d9b
- Copilot in OneDrive FAQ: https://support.microsoft.com/en-us/office/frequently-asked-questions-about-copilot-in-onedrive-1bd55d10-7c46-417c-ab3d-e9c7be346947
- Show changes in Excel: https://support.microsoft.com/office/show-changes-that-were-made-in-a-workbook-978ceea7-bbf6-4337-bca7-22e7cc9892e8
- AI Builder prompt prerequisites and limits, for the optional layer only: https://learn.microsoft.com/en-us/ai-builder/prebuilt-prompts
- Use prompts in Power Automate, for the optional layer only: https://learn.microsoft.com/en-us/ai-builder/use-a-custom-prompt-in-flow
