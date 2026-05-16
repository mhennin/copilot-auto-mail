# auto-email — Day One Setup

> Last updated: 2026-05-16
>
> This is the day-one build: the smallest version that is useful, safe, and able to learn immediately. It triages incoming mail, creates draft-only replies, proposes memory updates from incoming and sent mail, and sends one daily control email. Optional later features live in [SETUP_PHASE2.md](SETUP_PHASE2.md).

## What You Are Building

A Microsoft 365 Copilot Enterprise email assistant that:

1. Classifies incoming email into a few visible work buckets.
2. Creates draft replies for messages that look reply-worthy. It never sends.
3. Routes low-risk mail out of the Inbox after shadow-mode validation.
4. Builds memory from day one: incoming mail, sent mail, user draft edits, and new bootstrap documents.
5. Keeps every memory change auditable with source metadata, confidence tags, and a pending-review queue.
6. Sends one daily control email at 08:00 local time with digest summaries, memory changes, draft warnings, pending proposals, and health checks.

What this day-one build does not include: waiting-on-reply tracking, reply reminder addresses, snooze resurfacing, chat commands, advanced Outlook quick actions, automated threshold review, or reindex automation. Those are Phase 2.

## Two ways to build this

There are two routes that produce the same tenant state. **Pick one, or mix** — every script is idempotent, so you can run scripts for some steps and do others by hand.

| Route                                                                                                  | Time                     | When to choose                                                                                |
| ------------------------------------------------------------------------------------------------------ | ------------------------ | --------------------------------------------------------------------------------------------- |
| **Automated (recommended)** — [Prerequisites](#prerequisites) then [Automated build](#automated-build) | ~15 min + 2 manual steps | Default. Falls back to the matching manual section if anything fails.                         |
| **Manual (fallback / reference)** — sections 1-12 in order                                             | ~2 hours                 | Use when scripts can't run in your environment, or to understand exactly what the scripts do. |

### Automation map

Sections in this doc are tagged with one of three icons so you can tell at a glance whether a script handles them:

| Icon       | Meaning                                              |
| ---------- | ---------------------------------------------------- |
| **AUTO**   | Fully automated by `tools/*.ps1`                     |
| **MIX**    | Mostly automated; one short manual confirmation step |
| **MANUAL** | No public API — you have to click through the UI     |

| Section                              | Tag    | What handles it                                                                                       |
| ------------------------------------ | ------ | ----------------------------------------------------------------------------------------------------- |
| 1. Private SharePoint Site           | MIX    | `provision-sharepoint.ps1` creates the site/library/uploads; `validate-tenant.ps1` fails broad access |
| 2. Fill `_config.md`                 | AUTO   | `init-config.ps1`                                                                                     |
| 3. Identity interview                | MANUAL | run after agents are built (section 7)                                                                |
| 4. Bootstrap inputs                  | MANUAL | drop files into `/_bootstrap-inputs/`                                                                 |
| 5. SharePoint lists                  | AUTO   | `provision-sharepoint.ps1`                                                                            |
| 6. Graph connection                  | MANUAL | one Power Automate UI click                                                                           |
| 7. Copilot Studio agents             | MANUAL | no public provisioning API                                                                            |
| 8. Flow -1 (Outlook setup)           | AUTO   | `provision-outlook.ps1`                                                                               |
| 9. Flow 0 (Bootstrap)                | MIX    | `import-flows.ps1` (after first export and connection/agent setup)                                    |
| 10. Flow 1 (Triage)                  | MIX    | `import-flows.ps1` (after first export and connection/agent setup)                                    |
| 11. Flow 2 (Daily control email)     | MIX    | `import-flows.ps1` (after first export and connection/agent setup)                                    |
| 12. Flow 3 (Nightly memory learning) | MIX    | `import-flows.ps1` (after first export and connection/agent setup)                                    |

> Flows are tagged **MIX** because the first tenant has to author Flow 0 through Flow 3 by hand following sections 9-12 and then capture them with `.\tools\export-flows.ps1`. From the second tenant onward, `import-flows.ps1` re-deploys the captured templates after you create/remap the required connections and Copilot Studio agents.

## Prerequisites

The scripts in `tools/` need:

- **Windows with PowerShell 7+** — install from [aka.ms/powershell](https://aka.ms/powershell) if needed. Run scripts from `pwsh`, not the older Windows PowerShell 5.
- **Execution policy: RemoteSigned (or less restrictive)** for the current user. One-time:

  ```powershell
  Set-ExecutionPolicy -Scope CurrentUser RemoteSigned
  ```

- **PowerShell modules** — the scripts install these for your user with a Y/n prompt on first run; no admin needed:
  - `PnP.PowerShell` (≥ 2.4) — SharePoint site, library, and list provisioning
  - `Microsoft.Graph.Authentication`, `Microsoft.Graph.Users`, `Microsoft.Graph.Mail` (≥ 2.0) — Outlook folders and master categories

  If you'd rather pre-install:

  ```powershell
  Install-Module PnP.PowerShell, Microsoft.Graph.Authentication, Microsoft.Graph.Users, Microsoft.Graph.Mail -Scope CurrentUser
  ```

- **A PnP Entra app registration** — PnP.PowerShell 2.x requires a tenant-registered app for delegated sign-in. One-time, requires Global Admin (or Application Administrator):

  ```powershell
  Register-PnPEntraIDAppForInteractiveLogin -ApplicationName 'AutoEmailPnP' `
    -Tenant <yourtenant>.onmicrosoft.com -Interactive
  ```

  Copy the printed Client (Application) ID — `provision-sharepoint.ps1` will ask for it once and cache it.

- **Power Platform CLI (`pac`)** — optional, only needed for `import-flows.ps1`. Install with `winget install Microsoft.PowerPlatformCLI` or skip it and build flows manually using sections 9-12.

- **Tenant licenses & roles**:
  - M365 Copilot Enterprise license on your account
  - SharePoint Administrator (or Global Admin) to create the site
  - The default Power Automate environment is fine for day one

Run `.\tools\preflight.ps1` to verify all of the above at once.

## Automated build

After [Prerequisites](#prerequisites), open a `pwsh` session in this repo and run:

```powershell
.\tools\setup.ps1
```

That walks you through six phases with prompts between each, ~15 minutes total for the tenant foundations. State is saved in `tools/provision-state.json` so it's resumable — Ctrl-C is safe. Pass `-NonInteractive` to skip module-install and confirmation prompts when defaults are safe; pass `-SkipFlows` to skip the optional flow-import phase. If flow templates exist, `import-flows.ps1` imports them only after you confirm the target tenant's connections and Copilot Studio agents are ready.

### What `setup.ps1` runs

| #   | Phase                      | Covers SETUP.md section                                                          | Manual fallback if it fails                         |
| --- | -------------------------- | -------------------------------------------------------------------------------- | --------------------------------------------------- |
| 1   | `preflight.ps1`            | Prerequisites                                                                    | Run [the install commands](#prerequisites) yourself |
| 2   | `init-config.ps1`          | 2 (Fill `_config.md`)                                                            | Edit `auto-email/00-Identity/_config.md` by hand    |
| 3   | `provision-sharepoint.ps1` | 1 (Site/library/upload) + 5 (Lists)                                              | Sections 1 and 5                                    |
| 4   | `provision-outlook.ps1`    | 8 (Flow -1 — Outlook setup)                                                      | Section 8                                           |
| 5   | `validate-tenant.ps1`      | n/a — read-only check                                                            | Re-run the failed provisioning script               |
| 6   | `import-flows.ps1`         | 9-12 (Flows 0/1/2/3) — only after first export and manual connection/agent setup | Sections 9-12                                       |

Each script prints `[+]` for actions it took, `[=]` for things that already existed, `[!]` for warnings, and `[X]` for failures with a pointer to the matching section. Every script is idempotent — safe to re-run.

You can also run any single phase directly, in any order:

```powershell
.\tools\preflight.ps1
.\tools\init-config.ps1                                           # fills _config.md (12 prompts)
.\tools\provision-sharepoint.ps1 -TenantUrl https://{tenant}.sharepoint.com
.\tools\provision-outlook.ps1
.\tools\validate-tenant.ps1
.\tools\import-flows.ps1 -PrerequisitesReady                       # optional, after sections 6-7
```

### What still requires a human

| What                                                       | Why no script                                                                                  | When                                                                                                                         |
| ---------------------------------------------------------- | ---------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------- |
| Section 6 — Graph HTTP-with-Entra-ID connection            | Power Automate has no API to create connection references                                      | One UI click before importing flow templates                                                                                 |
| Section 7 — 5 Copilot Studio agents                        | Copilot Studio has no public provisioning API for M365 Copilot agents                          | Roughly 5-10 minutes of UI clicks before importing flow templates                                                            |
| Sections 3, 4 — Identity interview + bootstrap inputs      | Authoring tasks                                                                                | Once the agents in section 7 exist                                                                                           |
| Sections 9-12 — Flow 0 through Flow 3, _first tenant only_ | Flow JSON is dense and tenant-specific; capture a tested export instead of hand-authoring JSON | One-time per source tenant; subsequent tenants use `import-flows.ps1 -PrerequisitesReady` after connections and agents exist |

## User-Facing Buckets

The classifier keeps stable internal enum values, but the Outlook folders and documentation use friendlier names.

| User-facing bucket | Internal category       | Outlook category           | Folder action                                       |
| ------------------ | ----------------------- | -------------------------- | --------------------------------------------------- |
| Needs Reply        | `reply-needed`          | `AI: reply-needed`         | stays in Inbox; draft created                       |
| Read Later         | `read-only-important`   | `AI: read-only`            | moves to `Read Later` if confidence is high         |
| Drafts to Finish   | `follow-up-needs-fact`  | `AI: follow-up-needs-fact` | moves to `Drafts to Finish`; draft has placeholders |
| Needs My Judgment  | `follow-up-sensitive`   | `AI: follow-up-sensitive`  | moves to `Needs My Judgment`; no draft              |
| Digest             | `summarize-and-archive` | `AI: digest`               | moves to `Digest`; appears in daily control email   |
| Auto-Junk          | `auto-junk`             | `AI: auto-junk`            | moves to `Auto-Junk`; marked read                   |

## Day-One Checklist

Print this section and work top to bottom. `[A]` = a script does this for you; `[M]` = you do this by hand; `[MIX]` = script plus a short manual confirmation.

```text
Prepare
[M] □ Complete Prerequisites (PowerShell 7, exec policy, PnP Entra app)
[A] □ Run .\tools\preflight.ps1 — green check on modules & network
[A] □ Run .\tools\init-config.ps1 — fills /00-Identity/_config.md and auto-runs validate-kb.ps1 at the end
       (or fill every {REPLACE_ME:key} by hand, then run .\tools\validate-kb.ps1 manually)
[M] □ Browse /_bootstrap-inputs/examples/ for 10 minutes
[M] □ Drop resume, goals, reviews, and optional docs into /_bootstrap-inputs/

Build — one command: .\tools\setup.ps1 covers every [A] line below
[MIX] □ Provision SharePoint site, Knowledge library, 5 day-one lists; remove broad access if validation flags it  (provision-sharepoint.ps1)
[A] □ Provision Outlook folders + categories + capture folder IDs    (provision-outlook.ps1)
[M] □ Create the reusable Graph connection                            (section 6)
[M] □ Create the 5 Copilot Studio agents                              (section 7)
[M] □ Run the identity interview (auto-email-interview agent) — produces me.md,
       responsibilities.md (incl. ## Current Goals), and people stubs
       (depends on section 7 agents existing and SharePoint KB being uploaded above)
[M] □ Populate top 2-3 active projects in /10-Projects/ before flipping SHADOW_MODE=false
       (People files are intentionally minimal at Day One; Flow 0 + Flow 3 auto-learn from sent mail)
[MIX] □ Import or build Flow 0, Flow 1 (SHADOW_MODE=true), Flow 2, Flow 3
       — build them by hand (sections 9-12) on the first tenant, then export with
         .\tools\export-flows.ps1 so future tenants can run .\tools\import-flows.ps1 -PrerequisitesReady
[A] □ Run .\tools\validate-tenant.ps1 — green check on every artifact

Validate
[M] □ Run VALIDATION.md Day One smoke tests
[M] □ Confirm categories are applied but no mail moves while SHADOW_MODE=true
[M] □ Confirm drafts are created only in Drafts and never sent
[M] □ Confirm memory proposals auto-apply only when allowed, else queue in PendingProposals
[M] □ Watch at least 50 messages or 5 business days

Go Live
[M] □ Resolve every false archive/junk case
[M] □ Confirm banner-leak guard passes
[M] □ Set SHADOW_MODE=false

Daily Use
[M] □ Read the 08:00 auto-email control email
[M] □ Review pending memory proposals from the email link; set Status in SharePoint
[M] □ Edit or send draft replies from Outlook Drafts
```

## Prepare

### 1. Create the Private SharePoint Site &nbsp; _— [MIX via `provision-sharepoint.ps1` + permission confirmation]_

1. Go to `https://{yourtenant}.sharepoint.com`.
2. Create a Team site named `auto-email`.
3. Set privacy to **Private — only members can access this site**.
4. Confirm only your account is listed under site permissions. Remove broad groups such as "Everyone except external users."
5. Create a document library named `Knowledge`.
6. Upload the contents of the local `auto-email/` folder into that library, preserving folders such as `00-Identity/`, `10-Projects/`, and `40-Operations/`.
7. Save the library URL. It should look like `https://{tenant}.sharepoint.com/sites/auto-email/Knowledge`.

Use SharePoint instead of OneDrive because Copilot Studio grounding is more reliable against SharePoint document libraries.

`provision-sharepoint.ps1` creates the site/library and uploads the starter KB. It also checks for broad principals such as "Everyone except external users"; `validate-tenant.ps1` fails if those principals still have access. Remove any broad access in the SharePoint UI before go-live.

### 2. Fill `_config.md` &nbsp; _— [AUTO via `init-config.ps1`]_

Edit the local file `auto-email/00-Identity/_config.md` (it becomes `/Knowledge/00-Identity/_config.md` in SharePoint after `provision-sharepoint.ps1` uploads it) and replace every `{REPLACE_ME:<key>}` value:

- your email, name, first name, initial, and timezone
- company name and internal email domains
- customer and vendor domains, if relevant
- internal HR, legal, and payroll addresses

`init-config.ps1` prompts for each value and runs `validate-kb.ps1` at the end automatically. If you edit the file by hand, run the validator yourself:

```powershell
.\tools\validate-kb.ps1
```

The script is intentionally simple. It checks for unresolved config placeholders, category/list/folder drift, deprecated setup names, and references that make Phase 2 features sound required on day one.

### 3. Run the Identity Interview &nbsp; _— [MANUAL — requires the agent from section 7]_

Open `/Knowledge/00-Identity/_interview.md` with the `auto-email-interview` agent after you create that agent in the Build section. The interview fills:

- `/00-Identity/me.md`
- `/00-Identity/responsibilities.md` (includes the `## Current Goals` section)
- starter people stubs in `/20-People/_index.md`

Review the generated files and resolve obvious `[REVIEW: ...]` tags before Flow 0 bootstrap. You do not need perfect files to start; the system learns from day one. People files beyond the index are minimal at Day One — Flow 0 + Flow 3 auto-learn them from sent mail.

### 4. Drop Bootstrap Inputs &nbsp; _— [MANUAL — drop files into `/_bootstrap-inputs/`]_

In `/Knowledge/_bootstrap-inputs/`, add:

- current resume or CV
- current goals, OKRs, or performance goals
- past reviews in a `reviews/` subfolder
- optional job description, bio, org notes, or self-assessments

Keep the existing `pending/` and `processed/` folders. Flow 3 uses `pending/` for new documents after launch.

## Build (manual fallback / reference)

> If you ran `.\tools\setup.ps1` and every phase printed `[+]` or `[=]`, you can skim this whole section. It is the authoritative recovery doc — when a script fails it tells you which section number to complete by hand.

### 5. Create the Day-One SharePoint Lists &nbsp; _— [AUTO via `provision-sharepoint.ps1`]_

Create these lists in the `auto-email` SharePoint site. Use the names exactly; Power Automate references them by name.

#### `DigestQueue`

Stores messages that should appear in the daily control email.

| Column             | Type                                                   |
| ------------------ | ------------------------------------------------------ |
| Title              | single line text — email subject                       |
| MessageId          | single line text — current Graph message id            |
| OriginalMessageId  | single line text                                       |
| ConversationId     | single line text                                       |
| InternetMessageId  | single line text                                       |
| WebLink            | hyperlink                                              |
| FromAddress        | single line text                                       |
| Received           | date and time                                          |
| DigestSummary      | multi-line text                                        |
| Category           | choice: `read-only-important`, `summarize-and-archive` |
| Processed          | yes/no, default no                                     |
| ControlEmailSentAt | date and time                                          |

#### `AgentTelemetry`

Stores every classifier and flow decision.

| Column                   | Type                                                                                                                     |
| ------------------------ | ------------------------------------------------------------------------------------------------------------------------ |
| Title                    | single line text — `{Category}: {Subject}`                                                                               |
| MessageId                | single line text                                                                                                         |
| Subject                  | single line text                                                                                                         |
| FromAddress              | single line text                                                                                                         |
| Category                 | choice: reply-needed, read-only-important, follow-up-needs-fact, follow-up-sensitive, summarize-and-archive, auto-junk   |
| Confidence               | number, 0-1, 2 decimals                                                                                                  |
| RuleSlug                 | single line text                                                                                                         |
| RuleSlugsAlsoApplied     | multi-line text                                                                                                          |
| ProjectTag               | single line text                                                                                                         |
| DraftCreated             | yes/no                                                                                                                   |
| LatencyMsReceivedToDraft | number                                                                                                                   |
| UncertaintySource        | choice: none, missing_facts, sensitive_topic, ambiguous_intent, out_of_scope                                             |
| MemoryProposalsCount     | number                                                                                                                   |
| Rationale                | multi-line text                                                                                                          |
| RationaleTrace           | multi-line text — JSON                                                                                                   |
| KnowledgeUpdates         | multi-line text                                                                                                          |
| SecurityEvent            | yes/no, default no                                                                                                       |
| SecurityEventType        | choice: none, prompt_injection, protected_message, connector_failure, schema_failure, graph_failure, banner_leak_blocked |
| Source                   | choice: triage, bootstrap, nightly-memory, control-email, manual                                                         |
| SourceMessageLink        | hyperlink                                                                                                                |
| SchemaVersion            | single line text                                                                                                         |
| Timestamp                | date and time                                                                                                            |

#### `PendingProposals`

Stores memory changes that need review.

| Column               | Type                                                                      |
| -------------------- | ------------------------------------------------------------------------- |
| ProposalId           | single line text — `YYYYMMDD-HHMM-{slug}`                                 |
| TargetFile           | single line text                                                          |
| AppendUnderHeading   | single line text                                                          |
| Content              | multi-line text                                                           |
| Confidence           | number, 0-1                                                               |
| AutoApplyAttempted   | yes/no                                                                    |
| Source               | choice: received-mail, sent-mail, draft-edit, bootstrap, document, manual |
| SourceMessageId      | single line text                                                          |
| SourceConversationId | single line text                                                          |
| SourceTimestamp      | date and time                                                             |
| SourceExcerpt        | multi-line text                                                           |
| Reasoning            | multi-line text                                                           |
| Status               | choice: pending, accepted, edited, rejected                               |
| ResolvedAt           | date and time                                                             |
| ResolvedBy           | single line text                                                          |

#### `DraftAudit`

Stores AI drafts so Flow 3 can learn from your edits.

| Column            | Type                                      |
| ----------------- | ----------------------------------------- |
| DraftId           | single line text — Graph draft message id |
| ConversationId    | single line text                          |
| OriginalMessageId | single line text                          |
| DraftBodyText     | multi-line text                           |
| DraftBodyHtml     | multi-line text                           |
| Warnings          | multi-line text — JSON array              |
| Placeholders      | multi-line text — JSON array              |
| RuleSlug          | single line text                          |
| CreatedAt         | date and time                             |
| UserSentAt        | date and time                             |
| UserEditedBody    | multi-line text                           |

#### `BlackList`

Stores senders or domains that should go straight to Auto-Junk.

| Column  | Type                                 |
| ------- | ------------------------------------ |
| Pattern | single line text — address or domain |
| Scope   | choice: address, domain              |
| AddedBy | choice: manual, flow                 |
| AddedAt | date and time                        |
| Notes   | multi-line text                      |

### 6. Create the Graph Connection &nbsp; _— [MANUAL — no Power Automate API]_

In Power Automate, create one reusable `HTTP with Microsoft Entra ID` connection:

- Base Resource URL: `https://graph.microsoft.com/`
- Microsoft Entra ID Resource URI: `https://graph.microsoft.com/`
- Delegated permissions: `Mail.ReadWrite`

Do not grant or use `Mail.Send` for the day-one build. Drafts are created with Graph `createReply` and remain in Drafts for human review.

### 7. Create Copilot Studio Agents &nbsp; _— [MANUAL — no Copilot Studio provisioning API]_

Create these five agents. Disable general AI knowledge on all of them; use only specified sources.

| Agent                         | Purpose                                                               | Knowledge sources                                     |
| ----------------------------- | --------------------------------------------------------------------- | ----------------------------------------------------- |
| `auto-email-classifier`       | classify incoming mail, draft replies, propose memory updates         | auto-email SharePoint, My emails, People              |
| `auto-email-bootstrap`        | populate the KB from documents and recent email                       | auto-email SharePoint, bootstrap inputs               |
| `auto-email-memory-extractor` | nightly memory learning from sent mail, draft edits, and pending docs | auto-email SharePoint                                 |
| `auto-email-control-composer` | compose the daily control email                                       | auto-email SharePoint plus list data passed by Flow 2 |
| `auto-email-interview`        | run the identity interview                                            | none                                                  |

Paste the classifier instructions from [Classifier Reference](#classifier-reference) into `auto-email-classifier`.

### 8. Flow -1: Outlook Setup &nbsp; _— [AUTO via `provision-outlook.ps1`]_

Trigger: manually triggered flow.

Create these folders under Inbox:

- `Read Later`
- `Drafts to Finish`
- `Needs My Judgment`
- `Digest`
- `Auto-Junk`

Create these Outlook categories:

- `AI: reply-needed` — red
- `AI: read-only` — orange
- `AI: follow-up-needs-fact` — yellow
- `AI: follow-up-sensitive` — yellow
- `AI: digest` — gray
- `AI: auto-junk` — dark purple
- `AI: opt-out` — dark green
- `AI: needs-verify` — light yellow
- `AI: project-{shortid}` — one per active project, added later as projects are discovered

Store folder IDs in Power Automate environment variables:

- `ReadLaterFolderId`
- `DraftsToFinishFolderId`
- `NeedsMyJudgmentFolderId`
- `DigestFolderId`
- `AutoJunkFolderId`

### 9. Flow 0: Bootstrap &nbsp; _— [MIX — `import-flows.ps1` once templates and connections/agents exist; otherwise build by hand]_

Trigger: manually triggered flow with inputs:

- `sent_cap`, default `300`
- `received_cap`, default `300`

Stages:

1. Read documents in `/_bootstrap-inputs/`, excluding `examples/`, `pending/`, and `processed/`.
2. Fetch the most recent `sent_cap` sent messages by Graph.
3. Fetch the most recent `received_cap` received messages across non-system folders.
4. Call `auto-email-bootstrap` with stage names: `identity`, `voice`, `tone`, `people`, `projects`, `response-patterns`.
5. Write safe starter files directly only where the user expects bootstrap output. Queue uncertain or identity-sensitive facts in `PendingProposals`.
6. Send a bootstrap summary with files touched, review tags, and the top 10 review questions.

After bootstrap, spend up to 60 minutes reviewing the highest-impact files: `me.md`, `responsibilities.md` (incl. `## Current Goals`), `voice-and-tone.md`, top people, and active projects.

### 10. Flow 1: Incoming Triage and Memory Proposals &nbsp; _— [MIX — `import-flows.ps1` once templates and connections/agents exist; otherwise build by hand]_

Trigger: `Office 365 Outlook — When a new email arrives (V3)`, folder `Inbox`, concurrency `5`.

Set `SHADOW_MODE=true` for the first week.

Actions:

1. Early exits:
   - subject starts with `[noai]` → terminate
   - message or conversation has `AI: opt-out` → terminate
   - sender/domain matches `BlackList` → apply `AI: auto-junk`, move to `Auto-Junk` only when not in shadow mode, log telemetry, terminate
   - Confidential+ sensitivity or protected/encrypted body → classify as Needs My Judgment, no draft, log telemetry, terminate
2. Pull the last three messages in the same conversation by Graph and pass them as `conversation_context`.
3. Call `auto-email-classifier`.
4. Parse JSON. If parsing fails, categorize `AI: follow-up-sensitive`, log schema failure, and stop.
5. Apply the mapped Outlook category. In shadow mode, stop after category and telemetry.
6. In full mode:
   - Needs Reply and Drafts to Finish: create a draft reply with Graph `createReply`; validate the returned draft body against the banner-leak blacklist; patch only safe `draft_body_html` into the draft.
   - Read Later: move to `Read Later` if confidence is at or above `move_threshold`.
   - Needs My Judgment: move to `Needs My Judgment` if confidence is at or above `move_threshold`.
   - Digest: move to `Digest`, create a `DigestQueue` row.
   - Auto-Junk: move to `Auto-Junk`, mark read.
7. Process `memory_proposals`:
   - validate target file path is under `/Knowledge/00-Identity/`, `/Knowledge/10-Projects/`, `/Knowledge/20-People/`, or `/Knowledge/30-Style/`
   - reject `/Knowledge/40-Operations/` and `/Knowledge/00-Identity/_config.md`
   - require source message id, conversation id, timestamp, and supporting excerpt
   - auto-apply only when `auto_apply=true`, required metadata is present, and `split_required=false`
   - otherwise create a `PendingProposals` row
8. If a draft was created, write a `DraftAudit` row with the draft body, warnings, placeholders, rule slug, and original message id.
9. Always write an `AgentTelemetry` row.

### 11. Flow 2: Daily Control Email &nbsp; _— [MIX — `import-flows.ps1` once templates and connections/agents exist; otherwise build by hand]_

Trigger: recurrence, daily at 08:00 in `my_timezone`.

Send one email titled `auto-email control — {date}`.

Include:

- Digest: unprocessed `DigestQueue` rows since the prior control email.
- Memory changes: auto-applied lines from `AgentTelemetry.KnowledgeUpdates`, each with file path and source.
- Pending proposals: count plus up to 25 rows with target file, section, confidence, source excerpt, and a SharePoint list link.
- Draft warnings: drafts from `DraftAudit` with warnings or placeholders.
- Health: prior-day counts for categories, drafts created, schema failures, security events, and average draft latency.
- Shadow-mode reminder when `SHADOW_MODE=true`.

After sending, set included `DigestQueue` rows to `Processed=true` and `ControlEmailSentAt=utcNow()`.

### 12. Flow 3: Nightly Memory Learning &nbsp; _— [MIX — `import-flows.ps1` once templates and connections/agents exist; otherwise build by hand]_

Trigger: recurrence, daily at 22:00 in `my_timezone`.

Actions:

1. Fetch sent mail from the last 24 hours.
2. Match sent messages to open `DraftAudit` rows by `ConversationId`.
3. Store a line-level diff between the AI draft and the sent message in `DraftAudit.UserEditedBody`; set `UserSentAt`.
4. Process files in `/_bootstrap-inputs/pending/`, then move them to `/_bootstrap-inputs/processed/{date}/`.
5. Call `auto-email-memory-extractor` with sent mail, draft diffs, and extracted document text.
6. Apply the same memory proposal validation and auto-apply rules as Flow 1.
7. Apply user-reviewed `PendingProposals` rows where `Status` is `accepted` or `edited` and `ResolvedAt` is blank; then set `ResolvedAt`.
8. Log a telemetry summary. Do not send a separate nightly email; Flow 2 includes the results the next morning.

## Validate

Run [VALIDATION.md](VALIDATION.md) before changing `SHADOW_MODE` to false.

Minimum go-live targets:

| Metric                  | Target                                                |
| ----------------------- | ----------------------------------------------------- |
| Valid JSON rate         | 99%+                                                  |
| Category accuracy       | 85%+                                                  |
| False reply-needed rate | under 5%                                              |
| False archive/junk rate | 0 critical misses                                     |
| Draft body safety       | 0 banner/warning leaks                                |
| Draft path              | drafts only; no send-capable action                   |
| Memory metadata         | missing metadata always queues                        |
| Daily control email     | digest, memory, pending, warnings, health all present |
| DraftAudit              | row for every AI-created draft                        |

Watch at least 50 real messages or 5 business days, whichever comes later. Do not go live until every false archive/junk case has an explicit fix in rules, people, projects, blacklist, or responsibilities.

## Go Live

1. Keep a note of the date and the message count used for validation.
2. Set `SHADOW_MODE=false` in Flow 1.
3. Send yourself a test message and confirm:
   - category is applied
   - draft is created in Drafts when expected
   - no message sends automatically
   - memory proposal appears in `PendingProposals` or auto-applies with provenance
4. Watch the first daily control email after go-live.

## Daily Use

- Each morning, read the daily control email.
- Review pending memory proposals from the SharePoint list. Set `Status=accepted`, `edited`, or `rejected`; Flow 3 applies accepted/edited rows overnight.
- Edit and send AI drafts from Outlook Drafts.
- Add unwanted senders to `BlackList` manually in SharePoint.
- Use `AI: opt-out` or `[noai]` for threads the assistant should ignore.

## Phase 2

Once day one is stable, use [SETUP_PHASE2.md](SETUP_PHASE2.md) to add optional workflow features:

- Waiting on Replies
- Reply Reminders
- Snooze resurfacing
- Chat commands
- Advanced Outlook quick actions
- Monthly threshold review
- Reindex helper, only if verified in your tenant
- Base Copilot custom instructions

---

## Classifier Reference

Paste [prompts/auto-email-classifier.txt](prompts/auto-email-classifier.txt) into `auto-email-classifier`. Keep the prompt as a separate file so setup stays readable and prompt changes are easy to diff.

## Troubleshooting

### Agent returns markdown fences around JSON

Add this cleanup before `Parse JSON`:

````text
replace(replace(outputs('Send_a_message_to_your_agent')?['body/text'], '```json', ''), '```', '')
````

### Draft action sends instead of saving

Stop the flow. Day one only uses Graph `createReply` followed by `PATCH` to the returned draft message. Do not use Outlook `Reply to email`, Graph `/reply`, or any action requiring `Mail.Send`.

### Categories or folder moves fail

Confirm the Graph connection has delegated `Mail.ReadWrite` and that Flow -1 stored folder IDs in the environment variables.

### Knowledge updates do not affect classification immediately

Expected. SharePoint grounding can lag. Urgent operational controls should use Outlook categories or SharePoint lists such as `BlackList`; markdown files are for durable knowledge.

### PendingProposals queue grows

Use the daily control email to review the queue. If it grows above 25, pause auto-apply changes, reject stale proposals, and tighten memory proposal criteria before adding Phase 2 features.
