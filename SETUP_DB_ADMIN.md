# Microsoft 365 Copilot Email Triage POC Setup

Last reviewed: 2026-05-17

This guide describes a cautious Microsoft 365-native proof of concept for learning from your email history and work documents, maintaining an auditable personal work knowledge base, classifying new Outlook email, routing low-risk messages, creating reply drafts for review, and sending scheduled control summaries.

The design intentionally does **not** use SharePoint. The recommended long-term memory store is **Microsoft Dataverse**, surfaced through a simple model-driven Power App so a novice user can inspect and edit the system's knowledge without editing flows or prompts.

## Design Summary

Use three layers:

1. **Outlook and Microsoft Graph** are the system of record for email.
   - Incoming messages stay in Exchange/Outlook.
   - The POC stores message IDs, metadata, short evidence excerpts, classification decisions, and memory-source references in Dataverse.
   - Reply drafts are created with Microsoft Graph `createReply` and remain in Drafts for human review. The system never sends mail automatically in Phase 0.

2. **Dataverse is the canonical memory store.**
   - Store concise, structured records for your profile, projects, people, tone, rules, decisions, source documents, proposals, and digest items.
   - Enable Dataverse auditing and Dataverse search.
   - Expose the records in a model-driven Power App called **Email Memory Console**.
   - Use Copilot Studio Dataverse knowledge sources for grounded answers and Power Automate Dataverse actions for deterministic reads and writes.

3. **Power Automate runs the workflow.**
   - Scheduled and trigger-based flows fetch email, collect relevant Dataverse context, run strict structured prompts, update Dataverse, move messages, create drafts, and send summaries.
   - Human review is the default whenever the model is uncertain.
   - The first deployment runs in **log-only mode** before any folders or drafts are changed.

Copilot Studio is useful, but it should not be the only orchestrator for this POC. The most maintainable pattern is:

- Power Automate owns triggers, scheduled runs, folder moves, Graph calls, Dataverse upserts, and summary emails.
- Copilot Studio and prompt nodes perform bounded AI tasks: classify, summarize, extract memory proposals, and draft replies.
- A Copilot Studio control agent provides Q&A and review workflows over Dataverse memory.

## Answering the Storage Question

**Use Dataverse as the primary long-term memory.** It is the best balance for this POC because it is editable, auditable, searchable, security-aware, and directly usable by Power Automate, Power Apps, and Copilot Studio.

Avoid making markdown files, uploaded PDFs, or email exports the canonical memory. They are harder to edit safely, harder to audit by field, and easier to bloat. The system can still keep document uploads and generated snapshots as source records in Dataverse, but the operational memory should be concise Dataverse rows.

**Does Microsoft IQ come into play?** Microsoft now describes **Work IQ** as the context layer behind Microsoft 365 Copilot experiences, with Microsoft Graph and Dataverse-enriched context contributing to Copilot relevance. Treat Work IQ as ambient platform intelligence, not as an editable memory database. It can help Copilot experiences understand your work context, but this POC still needs Dataverse as the explicit, auditable memory store you control.

## What Phase 0 Does

Phase 0 implements:

- Bootstrap from resume, reviews, goals, and other user-supplied documents.
- Bootstrap from recent Sent Items to learn your voice, projects, responsibilities, people, and the kinds of mail you usually answer.
- Bootstrap from received and archived mail to learn teams, projects, sender roles, recurring topics, and important routing patterns.
- Classify every new incoming message into one of six buckets:
  - **Needs Reply**
  - **Read Later**
  - **Drafts to Finish**
  - **Needs My Judgment**
  - **Digest**
  - **Auto-Junk**
- Create reply drafts for high-confidence **Needs Reply** messages only.
- Move low-risk messages to Outlook folders when routing is enabled.
- Create or update memory records and memory proposals with source metadata and confidence.
- Email a control summary at 08:00, 12:00, and 16:00, or at 08:00 only if you want a single daily control email.

Phase 0 does **not**:

- Send email automatically.
- Delete mail.
- Accept chat commands that mutate data without review.
- Track waiting-on-reply or snooze messages.
- Depend on SharePoint.

## Clarifications To Confirm Before Production

The POC can be built with the assumptions below. Confirm these before moving beyond log-only mode:

- Is this for only your mailbox, or shared/delegated mailboxes too?
- Which folders should be included in historical bootstrap: Sent Items, Inbox, Archive, project folders, or all folders?
- How many months of history should Phase 0 process first? Recommended POC: last 90 days, then expand.
- Are there sensitivity labels or mail categories that must always force **Needs My Judgment** and prevent drafting?
- Are external senders allowed to trigger draft creation, or should drafts be internal-only during the POC?
- Do you have access to Dataverse, Copilot Studio, AI Builder/prompt nodes, and a Power Automate connector that can call Microsoft Graph?
- Does your tenant's Power Platform DLP policy allow Office 365 Outlook, Microsoft Dataverse, Copilot Studio, AI Builder/prompts, and Microsoft Graph/HTTP actions in the same business data group?

## Recommended POC Sequence

Use this order. It minimizes risk while still proving the full loop.

1. **Create the Dataverse memory schema and model-driven app.**
   - No email automation yet.
   - Confirm you can edit profile, project, person, and memory proposal records.

2. **Create Outlook folders and categories.**
   - Folders exist before flows try to move mail.
   - Categories make it easy to see what the system touched.

3. **Create the source-document bootstrap flow.**
   - Ingest resume, performance reviews, goals, role docs, project summaries, and known stakeholder notes.
   - Populate high-confidence profile, project, person, and voice records.
   - Create placeholders and memory proposals for uncertain details.

4. **Create the email-history bootstrap flow.**
   - Start with the last 90 days of Sent Items and Inbox.
   - Run in batches.
   - Populate or update Dataverse memory.
   - Send a bootstrap summary email.

5. **Create the incoming classifier in log-only mode.**
   - Trigger on new Inbox mail.
   - Classify and log decisions, but do not move messages or create drafts.
   - Review at least 50 classifications and tune thresholds.

6. **Enable low-risk folder moves.**
   - Enable moves only for high-confidence Digest, Read Later, and Auto-Junk.
   - Leave uncertain or sensitive messages in Inbox or **Needs My Judgment**.

7. **Enable draft creation.**
   - Create reply drafts only for high-confidence Needs Reply.
   - Include draft warnings and unknown placeholders.
   - Never send automatically.

8. **Add draft-edit learning.**
   - Compare generated drafts with your eventual sent replies.
   - Update tone and drafting rules through memory proposals.

## Outlook Setup

Create these folders in Outlook. A nested folder under Inbox is easiest for a POC:

- `Inbox/_AI Triage/Needs Reply`
- `Inbox/_AI Triage/Read Later`
- `Inbox/_AI Triage/Needs My Judgment`
- `Inbox/_AI Triage/Digest`
- `Inbox/_AI Triage/Auto-Junk`

Create these Outlook categories:

- `AI: Needs Reply`
- `AI: Draft Created`
- `AI: Read Later`
- `AI: Needs Judgment`
- `AI: Digest`
- `AI: Auto-Junk`
- `AI: Memory Updated`
- `AI: Log Only`

Do not create Outlook rules that move the same mail before Power Automate sees it. For Phase 0, let the flow trigger from the Inbox and then decide what to do.

## Dataverse Setup

Create a new Power Platform solution:

- Solution name: `Email Copilot POC`
- Publisher prefix example: `ecp`
- Environment: use a dedicated development or personal productivity environment with Dataverse enabled.

Create the following Dataverse tables. The names below are written for readability; your environment will add the publisher prefix.

### Table: Profile Memory

Purpose: what the system knows about you.

Columns:

- `Title` - single line text
- `Memory Type` - choice: Responsibility, Goal, Skill, Accomplishment, Preference, Boundary, Work Pattern, Other
- `Summary` - multiline text, concise and current
- `Details` - multiline text, optional deeper notes
- `Confidence` - choice: Low, Medium, High
- `Source Type` - choice: User Document, Sent Email, Received Email, Manual, Inferred
- `Source References` - multiline text with document IDs, internet message IDs, dates, and sender/recipient names
- `Status` - choice: Active, Needs Review, Superseded, Rejected
- `Last Verified On` - date
- `Unknowns` - multiline text

### Table: Project Memory

Purpose: each project, workstream, initiative, or recurring responsibility.

Columns:

- `Project Name` - primary name
- `Aliases` - multiline text
- `Executive Summary` - multiline text, 5-10 sentences max
- `Current Goals` - multiline text
- `Status` - choice: Active, Paused, Completed, Unknown
- `Open Issues` - multiline text
- `Open Todos` - multiline text
- `Key Decisions` - multiline text
- `People Involved` - multiline text, use names and roles
- `Response Guidance` - multiline text, how replies about this project should sound
- `References` - multiline text
- `Confidence` - choice: Low, Medium, High
- `Status Notes` - multiline text
- `Source References` - multiline text
- `Last Verified On` - date
- `Unknowns` - multiline text

### Table: Person Memory

Purpose: people you work with and how best to interact with them.

Columns:

- `Display Name` - primary name
- `Email Addresses` - multiline text
- `Organization` - single line text
- `Role` - single line text
- `Relationship To Me` - multiline text
- `Projects` - multiline text
- `Interaction Summary` - multiline text
- `Tone And Preferences` - multiline text
- `Commitments Or Expectations` - multiline text
- `Trust Level` - choice: Unknown, Low, Normal, High
- `Response Guidance` - multiline text
- `Source References` - multiline text
- `Confidence` - choice: Low, Medium, High
- `Last Verified On` - date
- `Unknowns` - multiline text

### Table: Voice And Drafting Rules

Purpose: concise rules for your email tone and drafting behavior.

Columns:

- `Rule Name` - primary name
- `Rule Type` - choice: Tone, Structure, Greeting, Closing, Escalation, Brevity, External, Internal, Do Not Say
- `Rule` - multiline text
- `Examples` - multiline text with short excerpts only
- `Applies To` - multiline text
- `Confidence` - choice: Low, Medium, High
- `Source References` - multiline text
- `Status` - choice: Active, Needs Review, Superseded

### Table: Classification Rules

Purpose: editable knobs for routing and drafting.

Columns:

- `Rule Name` - primary name
- `Bucket` - choice: Needs Reply, Read Later, Drafts to Finish, Needs My Judgment, Digest, Auto-Junk
- `Criteria` - multiline text
- `Examples` - multiline text
- `Minimum Confidence` - decimal number
- `Action` - choice: Log Only, Categorize, Move, Create Draft, Move And Draft
- `Folder Path` - single line text
- `Applies To` - choice: Internal, External, Both
- `Status` - choice: Active, Disabled

Seed these defaults:

| Bucket | Minimum Confidence | Initial Action |
| --- | ---: | --- |
| Needs Reply | 0.82 | Log Only, then Create Draft after calibration |
| Read Later | 0.80 | Log Only, then Move |
| Drafts to Finish | 0.90 | Log Only |
| Needs My Judgment | 0.50 | Categorize or Move |
| Digest | 0.78 | Log Only, then Move |
| Auto-Junk | 0.95 | Log Only, then Move |

### Table: Memory Proposals

Purpose: queue uncertain or important changes for review.

Columns:

- `Proposal Title` - primary name
- `Target Table` - choice: Profile Memory, Project Memory, Person Memory, Voice And Drafting Rules, Classification Rules
- `Target Record` - single line text or lookup if you prefer
- `Change Type` - choice: Create, Update, Supersede, Clarify, Delete
- `Proposed Summary` - multiline text
- `Proposed Details` - multiline text
- `Reason` - multiline text
- `Source Type` - choice: User Document, Sent Email, Received Email, Draft Edit, Manual
- `Source References` - multiline text
- `Confidence Score` - decimal number
- `Risk` - choice: Low, Medium, High
- `Status` - choice: Pending Review, Auto-Applied, Accepted, Rejected, Needs More Info
- `Reviewer Notes` - multiline text
- `Created By Flow` - single line text

### Table: Email Decision Log

Purpose: every classification decision and action.

Columns:

- `Message Subject` - primary name
- `Internet Message ID` - single line text
- `Graph Message ID` - single line text
- `Conversation ID` - single line text
- `Received Or Sent On` - date/time
- `From` - single line text
- `To` - multiline text
- `Bucket` - choice
- `Confidence Score` - decimal number
- `Action Taken` - choice: None, Categorized, Moved, Draft Created, Proposal Created, Error
- `Destination Folder` - single line text
- `Draft Message ID` - single line text
- `Rationale` - multiline text, brief evidence summary only
- `Warnings` - multiline text
- `Memory Changes` - multiline text
- `Flow Run ID` - single line text
- `Status` - choice: Logged, Completed, Error, Reviewed

### Table: Digest Items

Purpose: items to include in the 08:00, 12:00, and 16:00 summaries.

Columns:

- `Digest Title` - primary name
- `Source Message ID` - single line text
- `Source Date` - date/time
- `Sender` - single line text
- `Bucket` - choice
- `Summary` - multiline text
- `Why It Matters` - multiline text
- `Suggested Human Action` - multiline text
- `Included In Digest` - yes/no
- `Digest Sent On` - date/time

### Table: Source Documents

Purpose: resume, reviews, goals, role documents, and other bootstrap documents.

Columns:

- `Document Name` - primary name
- `Document Type` - choice: Resume, Goals, Performance Review, Role Description, Project Notes, Stakeholder Notes, Other
- `Document File` - file column
- `Extracted Text` - multiline text, optional if your flow extracts text separately
- `Processing Status` - choice: New, Processed, Error, Ignored
- `Summary` - multiline text
- `Source Date` - date
- `Notes` - multiline text

### Table: Runtime Config

Purpose: novice-editable settings.

Columns:

- `Setting Name` - primary name
- `Setting Value` - multiline text
- `Description` - multiline text
- `Status` - choice: Active, Disabled

Seed these settings:

- `DryRun` = `true`
- `AllowFolderMoves` = `false`
- `AllowDraftCreation` = `false`
- `AllowAutoApplyMemory` = `true`
- `AutoApplyMemoryMinimumConfidence` = `0.92`
- `ExternalDraftMinimumConfidence` = `0.90`
- `InternalDraftMinimumConfidence` = `0.82`
- `DigestTimesLocal` = `08:00,12:00,16:00`
- `BootstrapHistoryDays` = `90`
- `MaxMessagesPerBootstrapRun` = `100`
- `SensitiveCategoryForceJudgment` = `true`

## Dataverse Audit And Search

Enable auditing:

1. In Power Platform admin center, enable auditing for the environment.
2. Enable auditing on the memory tables above.
3. Enable auditing on important columns such as summaries, details, status, confidence, reviewer notes, and source references.

Enable Dataverse search:

1. In Power Platform admin center, turn on Dataverse search.
2. For each memory table, update the Quick Find view.
3. Add searchable text columns such as project name, aliases, summaries, people, email addresses, voice rules, source references, and unknowns.
4. Save and publish.

Dataverse search indexing can take several minutes. Updated knowledge may not be available to Copilot Studio immediately.

## Model-Driven App Setup

Create a model-driven Power App named **Email Memory Console** inside the solution.

Add pages for:

- Profile Memory
- Project Memory
- Person Memory
- Voice And Drafting Rules
- Classification Rules
- Memory Proposals
- Email Decision Log
- Digest Items
- Source Documents
- Runtime Config

Create these views:

- **Pending Memory Review** on Memory Proposals where Status equals Pending Review or Needs More Info.
- **Recent Email Decisions** on Email Decision Log sorted by Received Or Sent On descending.
- **Low Confidence Decisions** where Confidence Score is below 0.75.
- **Active Projects** where Status equals Active.
- **People With Unknowns** where Unknowns contains data.
- **Active Voice Rules** where Status equals Active.
- **Config Active Settings** where Status equals Active.

Use editable grids for novice maintenance if your tenant allows them.

## Power Platform DLP Setup

Ask your admin to confirm a DLP policy that allows these connectors together:

- Office 365 Outlook
- Microsoft Dataverse
- Microsoft Dataverse legacy only if your tenant still needs it
- Microsoft Copilot Studio
- AI Builder or prompt actions
- HTTP with Microsoft Entra ID, HTTP, or the approved Microsoft Graph connector available in your tenant

Keep consumer connectors out of the flow. If DLP blocks HTTP, use the Office 365 Outlook connector where possible and keep Graph-specific draft threading as a later admin-approved step.

Power Platform DLP groups matter: if one flow mixes a Business connector with a Non-business connector, it can be blocked. Copilot Studio data policy enforcement is also active in modern tenants, so blocked unauthenticated chat or connector policies can prevent publishing.

## Microsoft Graph Setup

For the best Outlook fidelity, use Microsoft Graph for:

- Creating threaded reply drafts.
- Updating the draft body.
- Moving messages by folder ID.
- Reading historical Sent Items, Inbox, Archive, and selected folders.
- Reading delta changes by folder for later incremental sync.

For a single-user POC, delegated permissions are usually enough. The least privileged Graph permission for `createReply` is `Mail.ReadWrite`.

Recommended Graph practices:

- Add request header `Prefer: IdType="ImmutableId"` when reading, creating drafts, and storing message IDs. Normal Outlook item IDs can change when messages move folders.
- Store `internetMessageId`, `conversationId`, received/sent date, sender, and subject in addition to the Graph ID.
- Store only short excerpts in Dataverse. Keep raw messages in Outlook.

Useful Graph calls:

```http
POST https://graph.microsoft.com/v1.0/me/messages/{message-id}/createReply
Prefer: IdType="ImmutableId"
```

```http
PATCH https://graph.microsoft.com/v1.0/me/messages/{draft-message-id}
Prefer: IdType="ImmutableId"
Content-Type: application/json

{
  "body": {
    "contentType": "HTML",
    "content": "<p>Draft body goes here.</p>"
  },
  "categories": ["AI: Draft Created"]
}
```

```http
POST https://graph.microsoft.com/v1.0/me/messages/{message-id}/move
Prefer: IdType="ImmutableId"
Content-Type: application/json

{
  "destinationId": "{folder-id}"
}
```

```http
GET https://graph.microsoft.com/v1.0/me/mailFolders/sentitems/messages?$select=id,internetMessageId,conversationId,subject,from,toRecipients,ccRecipients,sentDateTime,bodyPreview,body&$top=25
Prefer: IdType="ImmutableId"
```

```http
GET https://graph.microsoft.com/v1.0/me/mailFolders/inbox/messages/delta?$select=id,internetMessageId,conversationId,subject,from,receivedDateTime,bodyPreview,isRead,categories
Prefer: IdType="ImmutableId"
```

## Copilot Studio Agent Setup

Create an agent named **Email Memory Steward**.

Use Dataverse knowledge sources:

- Profile Memory
- Project Memory
- Person Memory
- Voice And Drafting Rules
- Classification Rules
- Memory Proposals

When adding Dataverse tables as knowledge, write detailed source descriptions and add synonyms/glossary terms. This materially improves retrieval quality.

Suggested source descriptions:

- **Profile Memory:** "Concise facts about the user: role, responsibilities, accomplishments, goals, skills, work preferences, decision boundaries, and current work patterns. Use this source when deciding whether an email relates to the user's role or when drafting in the user's professional context."
- **Project Memory:** "Current and historical project context: project aliases, goals, issues, todos, people, decisions, references, and response guidance. Use this source before answering or drafting about any project or workstream."
- **Person Memory:** "Known collaborators, their email addresses, roles, relationship to the user, interaction history, tone preferences, projects, and best way to communicate with them. Use this source before drafting replies to or about a person."
- **Voice And Drafting Rules:** "The user's email style, tone, formatting preferences, greetings, closings, escalation patterns, and phrases to avoid. Use this source before creating or revising any email draft."
- **Classification Rules:** "Editable rules for routing email into buckets such as Needs Reply, Read Later, Needs My Judgment, Digest, and Auto-Junk. Use this source when explaining or reviewing classifications."
- **Memory Proposals:** "Pending and historical proposed knowledge updates, including confidence, risk, source metadata, reviewer notes, and status."

Use these main agent instructions:

```text
You are Email Memory Steward, a cautious assistant that helps maintain an auditable personal work knowledge base and explain email triage decisions.

Primary goals:
1. Help the user understand and improve their Dataverse memory about profile, projects, people, voice, and email rules.
2. Explain why an email was classified a certain way using only available source metadata and knowledge records.
3. Help review memory proposals and identify missing information.
4. Never send email, delete email, or claim an email action occurred unless a connected tool returns a successful result.

Knowledge requirements:
- Before answering questions about the user's work, projects, people, tone, email rules, or decisions, use the relevant Dataverse knowledge sources.
- Prefer specific records over general patterns.
- If knowledge is missing, conflicting, stale, or low confidence, say what is missing and ask for human confirmation.
- Do not infer a person's role, project status, deadline, commitment, or preference unless it is explicitly supported by a source record or a direct user statement.

Safety and quality rules:
- Be conservative. When uncertain, route to human judgment.
- Distinguish facts from inferences.
- Do not reveal raw private email content unless the user explicitly asks about that specific source and has access.
- Keep answers concise and include record names or source references when helpful.
- Do not create hidden assumptions. Use placeholders such as [confirm owner], [confirm deadline], or [confirm project status] when information is needed.

Mutation rules:
- For any proposed memory change, create or update a Memory Proposal first unless the user explicitly asks you to make the change directly.
- For high-risk changes involving people, commitments, deadlines, performance, legal, HR, security, or external customers, require explicit human approval.
- When a change is made, summarize what changed, why, confidence, and source references.
```

Create explicit topics or agent flows for:

- `Review pending memory proposals`
- `Explain an email decision`
- `Update a project memory`
- `Update a person memory`
- `Update voice rules`
- `Pause email triage`
- `Resume email triage`

Keep operational email actions in Power Automate flows. The agent should review and explain, not independently route mail.

## Power Automate Flow 1: Bootstrap Source Documents

Name: `EM00 - Bootstrap Source Documents`

Trigger: manual button or Dataverse row selected from Source Documents.

Purpose: extract stable facts from resume, reviews, goals, and project documents into memory tables.

Actions:

1. Get unprocessed Source Documents where Processing Status is New.
2. Extract text.
   - Use AI Builder document text extraction, a prompt node that accepts document content, or an approved document extraction connector.
   - If extraction is unavailable, paste text into `Extracted Text` manually for the POC.
3. Retrieve current Profile, Project, Person, and Voice memory rows.
4. Run the **Bootstrap Document Extraction Prompt** below.
5. For each returned high-confidence memory item:
   - Upsert into the target memory table if confidence is at or above `AutoApplyMemoryMinimumConfidence`.
   - Otherwise create a Memory Proposal.
6. For each returned unknown:
   - Add it to the relevant record's `Unknowns` field or create a Memory Proposal with Status `Needs More Info`.
7. Update Source Document status to Processed.
8. Send a bootstrap summary email to yourself.

### Bootstrap Document Extraction Prompt

Use structured JSON output.

```text
You are extracting durable personal work knowledge from a user-provided document for an auditable Dataverse memory system.

Inputs:
- Document metadata: {document_metadata}
- Document text: {document_text}
- Existing knowledge packet: {existing_knowledge_packet}
- Current date: {current_date}

Task:
Extract only information that is useful for future email classification, reply drafting, project understanding, person understanding, or user profile understanding.

Rules:
- Do not invent facts.
- Treat the document as stronger evidence when it is authored by or officially about the user.
- Preserve source metadata for every proposed fact.
- Prefer concise, durable summaries over long excerpts.
- Mark anything stale, ambiguous, conflicting, or missing as an unknown or proposal.
- Do not include sensitive personal details unless they directly affect professional email decisions.
- If a claim changes an existing record, describe the delta instead of repeating the whole record.

Return JSON with this schema:
{
  "profile_updates": [
    {
      "title": "",
      "memory_type": "Responsibility|Goal|Skill|Accomplishment|Preference|Boundary|Work Pattern|Other",
      "summary": "",
      "details": "",
      "confidence_score": 0.0,
      "source_references": "",
      "recommended_status": "Active|Needs Review",
      "unknowns": ""
    }
  ],
  "project_updates": [
    {
      "project_name": "",
      "aliases": "",
      "executive_summary": "",
      "current_goals": "",
      "status": "Active|Paused|Completed|Unknown",
      "open_issues": "",
      "open_todos": "",
      "key_decisions": "",
      "people_involved": "",
      "response_guidance": "",
      "confidence_score": 0.0,
      "source_references": "",
      "unknowns": ""
    }
  ],
  "person_updates": [
    {
      "display_name": "",
      "email_addresses": "",
      "role": "",
      "relationship_to_user": "",
      "projects": "",
      "interaction_summary": "",
      "tone_and_preferences": "",
      "response_guidance": "",
      "confidence_score": 0.0,
      "source_references": "",
      "unknowns": ""
    }
  ],
  "voice_rules": [
    {
      "rule_name": "",
      "rule_type": "Tone|Structure|Greeting|Closing|Escalation|Brevity|External|Internal|Do Not Say",
      "rule": "",
      "examples": "",
      "applies_to": "",
      "confidence_score": 0.0,
      "source_references": ""
    }
  ],
  "memory_proposals": [
    {
      "proposal_title": "",
      "target_table": "",
      "change_type": "Create|Update|Supersede|Clarify|Delete",
      "proposed_summary": "",
      "proposed_details": "",
      "reason": "",
      "risk": "Low|Medium|High",
      "confidence_score": 0.0,
      "source_references": ""
    }
  ],
  "bootstrap_summary": {
    "important_new_facts": "",
    "uncertainties_for_user": "",
    "recommended_next_documents": ""
  }
}
```

## Power Automate Flow 2: Bootstrap Email History

Name: `EM01 - Bootstrap Email History`

Trigger: manual.

Purpose: learn from sent and received mail without changing historical messages.

Recommended first run:

- Last 90 days.
- Sent Items first.
- Inbox second.
- Archive or project folders after the first review.
- Maximum 100 messages per run.

Actions:

1. Read Runtime Config:
   - `BootstrapHistoryDays`
   - `MaxMessagesPerBootstrapRun`
2. Use Microsoft Graph or Office 365 Outlook to fetch Sent Items.
3. Fetch Inbox and selected archive/project folders.
4. For each message:
   - Normalize sender, recipients, subject, date, conversation ID, and short body text.
   - Remove quoted history where possible.
   - Do not store full body in Dataverse unless your compliance policy allows it.
5. Batch messages into groups of 10-20.
6. Run the **Sent Mail Learning Prompt** for sent messages.
7. Run the **Received Mail Learning Prompt** for received messages.
8. Upsert high-confidence memory updates.
9. Create Memory Proposals for uncertain, inferred, sensitive, or conflicting items.
10. Log a summary in Email Decision Log or a dedicated bootstrap run summary if you add one.
11. Email yourself:
    - records created
    - records updated
    - pending proposals
    - uncertainties
    - errors

### Sent Mail Learning Prompt

```text
You are learning the user's email voice, responsibilities, projects, priorities, and collaboration patterns from messages the user already sent.

Inputs:
- Sent message batch: {sent_message_batch}
- Existing knowledge packet: {existing_knowledge_packet}
- Current date: {current_date}

Task:
Extract durable, useful knowledge for future email triage and draft generation.

Rules:
- Sent mail is strong evidence of the user's voice and what the user considered worth responding to.
- Sent mail is moderate evidence of project facts unless the user stated the fact directly.
- Never treat a polite phrase as a commitment unless the message clearly commits the user to an action, owner, date, or decision.
- Capture tone as reusable rules, not long examples.
- Capture recurring recipients and how the user interacts with them.
- Prefer concise memory updates. Avoid storing full email text.
- If the evidence is weak, create a proposal instead of an auto-update.

Return JSON:
{
  "voice_rules": [
    {
      "rule_name": "",
      "rule_type": "Tone|Structure|Greeting|Closing|Escalation|Brevity|External|Internal|Do Not Say",
      "rule": "",
      "evidence_summary": "",
      "confidence_score": 0.0,
      "source_references": ""
    }
  ],
  "reply_patterns": [
    {
      "pattern_name": "",
      "when_user_replies": "",
      "when_user_does_not_reply": "",
      "routing_hint": "Needs Reply|Read Later|Needs My Judgment|Digest|Auto-Junk",
      "confidence_score": 0.0,
      "source_references": ""
    }
  ],
  "profile_updates": [],
  "project_updates": [],
  "person_updates": [],
  "memory_proposals": [],
  "uncertainties": [
    {
      "question_for_user": "",
      "why_it_matters": "",
      "source_references": ""
    }
  ]
}
```

### Received Mail Learning Prompt

```text
You are learning the user's work context from received and archived emails.

Inputs:
- Received message batch: {received_message_batch}
- Existing knowledge packet: {existing_knowledge_packet}
- Current date: {current_date}

Task:
Extract project, people, team, issue, todo, and routing knowledge that will help future classification and drafts.

Rules:
- Received mail is useful evidence about senders, projects, issues, and requested actions.
- Do not assume the user agreed with or accepted anything merely because they received it.
- Do not infer personality traits beyond communication preferences directly supported by repeated interactions.
- Critical issues, deadlines, blockers, and explicit asks should become memory updates or proposals with source metadata.
- If a message seems sensitive, private, legal, HR-related, security-related, or performance-related, create a proposal and require human review.
- Prefer concise current-state summaries.

Return JSON:
{
  "project_updates": [],
  "person_updates": [],
  "classification_rule_suggestions": [
    {
      "rule_name": "",
      "bucket": "Needs Reply|Read Later|Needs My Judgment|Digest|Auto-Junk",
      "criteria": "",
      "examples": "",
      "minimum_confidence": 0.0,
      "risk": "Low|Medium|High",
      "source_references": ""
    }
  ],
  "important_issues_or_todos": [
    {
      "title": "",
      "project_or_person": "",
      "summary": "",
      "suggested_memory_target": "",
      "confidence_score": 0.0,
      "source_references": ""
    }
  ],
  "memory_proposals": [],
  "uncertainties": []
}
```

## Power Automate Flow 3: Incoming Email Classifier

Name: `EM10 - Incoming Email Classifier`

Trigger: Office 365 Outlook `When a new email arrives (V3)` on Inbox.

Initial mode: log-only.

Actions:

1. Read Runtime Config.
2. Get full message details.
3. If the message is from yourself, a system no-reply sender, or already categorized by this POC, skip or log.
4. Normalize the message:
   - sender
   - recipients
   - subject
   - date
   - body preview
   - short body text
   - attachments present yes/no
   - categories and sensitivity indicators available to the flow
5. Build a `KnowledgePacket`:
   - matching Person Memory by sender email
   - matching Project Memory by subject/body keywords and aliases
   - active Profile Memory
   - active Voice And Drafting Rules
   - active Classification Rules
   - recent Email Decision Log rows for the sender or conversation
6. Run the **Incoming Classification Prompt**.
7. Log the decision in Email Decision Log.
8. If prompt returns memory updates:
   - Auto-apply only if confidence is above threshold, risk is low, and source is explicit.
   - Otherwise create Memory Proposals.
9. If `DryRun` is true:
   - Apply category `AI: Log Only` only if you want visible marking.
   - Do not move.
   - Do not draft.
10. If folder moves are enabled:
    - Move high-confidence Read Later, Digest, and Auto-Junk.
    - Move or categorize Needs My Judgment.
    - Do not move Needs Reply until draft creation is working reliably.
11. If draft creation is enabled and bucket is Needs Reply:
    - Run the **Reply Draft Prompt**.
    - Create the reply draft with Graph `createReply`.
    - Patch the draft body.
    - Categorize the original message and draft.
    - Log draft ID and warnings.

### Incoming Classification Prompt

Use structured JSON output.

```text
You classify one incoming email for a cautious executive-assistant-style Outlook automation.

Inputs:
- Email: {email_json}
- KnowledgePacket: {knowledge_packet_json}
- RuntimeConfig: {runtime_config_json}
- Current date/time: {current_datetime}

Allowed buckets:
- Needs Reply: The user likely should respond, and a draft may be useful.
- Read Later: The user should read directly, but no reply is likely needed.
- Drafts to Finish: This is about an existing draft or incomplete response the user needs to finish.
- Needs My Judgment: Human judgment is needed because the request is ambiguous, sensitive, high impact, or confidence is low.
- Digest: Low-risk informational mail suitable for summary.
- Auto-Junk: Low-value automated, promotional, or irrelevant mail. Never delete; only move if very high confidence.

Classification rules:
- Prefer Needs My Judgment when evidence is incomplete or conflicting.
- Prefer Read Later over Digest when the message contains important project, deadline, decision, escalation, customer, people, or leadership information.
- Use Needs Reply only when there is an explicit ask, expected response, direct question, approval request, decision request, meeting coordination, blocker, or a pattern in sent mail showing the user normally replies to this kind of message.
- External senders require higher confidence for draft creation.
- Sensitive, HR, legal, compensation, performance, security, incident, privacy, or confidential-label-related mail must be Needs My Judgment unless the knowledge packet contains an explicit safe handling rule.
- Newsletters, broad announcements, receipts, routine system notifications, and FYI-only messages should usually be Digest or Auto-Junk depending on relevance.
- Never assume the user's position, deadline, decision, or commitment if it is not in the email or KnowledgePacket.

Memory rules:
- Extract possible memory changes only when the email contains durable information about projects, people, responsibilities, todos, issues, decisions, or preferences.
- Mark memory changes as proposals unless the fact is explicit, low-risk, and high-confidence.
- Every memory proposal must include source metadata.

Return JSON:
{
  "bucket": "Needs Reply|Read Later|Drafts to Finish|Needs My Judgment|Digest|Auto-Junk",
  "classification_confidence": 0.0,
  "draft_recommended": true,
  "move_recommended": true,
  "target_folder": "",
  "outlook_category": "",
  "brief_rationale": "",
  "evidence": [
    {
      "type": "email|knowledge|pattern",
      "summary": "",
      "source_reference": ""
    }
  ],
  "risks_or_warnings": [
    {
      "risk": "",
      "severity": "Low|Medium|High",
      "requires_human_review": true
    }
  ],
  "important_details_for_digest": {
    "summary": "",
    "why_it_matters": "",
    "suggested_human_action": ""
  },
  "memory_updates": [
    {
      "target_table": "Profile Memory|Project Memory|Person Memory|Voice And Drafting Rules|Classification Rules",
      "target_record_hint": "",
      "change_type": "Create|Update|Clarify",
      "proposed_summary": "",
      "proposed_details": "",
      "confidence_score": 0.0,
      "risk": "Low|Medium|High",
      "source_references": "",
      "auto_apply_recommended": false
    }
  ],
  "missing_information": [
    {
      "question": "",
      "why_needed": ""
    }
  ]
}
```

## Power Automate Flow 4: Reply Draft Creation

This can be part of `EM10` or a child flow named `EM11 - Create Reply Draft`.

Inputs:

- Email JSON
- Classification result
- KnowledgePacket
- Runtime Config

Actions:

1. Confirm `AllowDraftCreation` is true.
2. Confirm bucket is Needs Reply.
3. Confirm confidence is above the internal or external draft threshold.
4. Confirm no high-severity warning requires human review.
5. Run the Reply Draft Prompt.
6. Call Graph `createReply`.
7. Patch the draft with generated HTML body.
8. Categorize original email as `AI: Needs Reply` and draft as `AI: Draft Created`.
9. Log draft ID, warnings, and unknown placeholders.

### Reply Draft Prompt

```text
You draft a reply for the user to review. You never send the email.

Inputs:
- Incoming email: {email_json}
- Classification result: {classification_json}
- KnowledgePacket: {knowledge_packet_json}
- Current date/time: {current_datetime}

Drafting rules:
- Use the user's Voice And Drafting Rules from the KnowledgePacket.
- Use relevant Profile, Project, and Person Memory.
- Be concise, clear, and professional.
- Answer only what can be answered from the email and KnowledgePacket.
- Do not invent facts, dates, owners, commitments, approvals, decisions, or project status.
- Use bracketed placeholders for missing information, such as [confirm date], [confirm owner], or [confirm position].
- If the email asks for a decision and the knowledge is insufficient, draft a response that acknowledges receipt and says the user will review, rather than making the decision.
- If there is any high-risk issue, produce a draft warning and a conservative draft.
- Do not include internal rationale in the email body.
- Do not over-apologize.
- Do not add enthusiasm that is not supported by the user's voice rules.

Return JSON:
{
  "draft_subject_hint": "",
  "draft_body_html": "",
  "draft_body_plaintext": "",
  "draft_confidence": 0.0,
  "warnings_for_user": [
    {
      "warning": "",
      "severity": "Low|Medium|High"
    }
  ],
  "placeholders_requiring_user_input": [
    {
      "placeholder": "",
      "why_needed": ""
    }
  ],
  "knowledge_used": [
    {
      "record_or_source": "",
      "how_used": ""
    }
  ],
  "memory_updates": [
    {
      "target_table": "",
      "target_record_hint": "",
      "change_type": "Create|Update|Clarify",
      "proposed_summary": "",
      "confidence_score": 0.0,
      "risk": "Low|Medium|High",
      "source_references": ""
    }
  ]
}
```

## Power Automate Flow 5: Digest And Control Email

Name: `EM20 - Digest and Control Email`

Trigger: scheduled at 08:00, 12:00, and 16:00 local time. If you want one daily control email, use only 08:00.

Purpose: summarize triaged mail, memory changes, draft warnings, pending proposals, and health.

Actions:

1. Find Digest Items where `Included In Digest` is false.
2. Find new Email Decision Log rows since the last digest.
3. Find draft records created since the last digest.
4. Find Memory Proposals pending review.
5. Find memory rows updated since the last digest.
6. Find flow errors.
7. Run the Digest Prompt.
8. Send the email to yourself.
9. Mark digest items as included.

### Digest Prompt

```text
You create a concise control email for the user about email triage and memory updates.

Inputs:
- Digest items: {digest_items_json}
- Email decisions: {email_decisions_json}
- Drafts created: {drafts_json}
- Memory changes: {memory_changes_json}
- Pending proposals: {pending_proposals_json}
- Flow health: {flow_health_json}
- Current date/time: {current_datetime}

Rules:
- Put urgent human actions first.
- Separate drafts needing review from informational summaries.
- Include memory changes made automatically and memory proposals awaiting review.
- Include warnings when the system was uncertain.
- Include health metrics: processed count, draft count, moved count, proposal count, error count.
- Keep it scannable. Do not include raw full email bodies.
- If no action is needed, say that directly.

Return HTML suitable for an Outlook email with these sections:
1. Action Needed
2. Drafts Waiting In Outlook
3. Important Mail To Read
4. Digest Summary
5. Memory Added Or Changed
6. Pending Memory Proposals
7. System Health
```

## Power Automate Flow 6: Draft Edit Learning

Name: `EM30 - Draft Edit Learning`

Trigger: scheduled nightly or manual.

Purpose: learn from how you changed AI-created drafts before sending.

Actions:

1. Find Email Decision Log rows with Draft Message ID and no review status.
2. Search Sent Items for messages in the same conversation after draft creation.
3. Compare generated draft plaintext with sent reply plaintext.
4. Run the Draft Edit Learning Prompt.
5. Create Voice And Drafting Rules proposals.
6. Update Email Decision Log as reviewed.

### Draft Edit Learning Prompt

```text
You compare an AI-generated draft with the final email the user sent to improve future drafting rules.

Inputs:
- Original incoming email metadata: {incoming_email_json}
- Generated draft: {draft_text}
- Final sent reply: {sent_reply_text}
- Existing voice rules: {voice_rules_json}

Task:
Identify reusable drafting lessons. Do not overfit to one message.

Rules:
- Focus on tone, structure, brevity, specificity, commitments, phrasing, and omitted content.
- Treat the sent reply as stronger evidence than the generated draft.
- Create proposals rather than direct changes unless the same pattern appears repeatedly.
- Do not store sensitive content. Summarize the pattern.

Return JSON:
{
  "voice_rule_proposals": [
    {
      "rule_name": "",
      "rule_type": "Tone|Structure|Greeting|Closing|Escalation|Brevity|External|Internal|Do Not Say",
      "rule": "",
      "evidence_summary": "",
      "confidence_score": 0.0,
      "risk": "Low|Medium|High"
    }
  ],
  "classification_lessons": [
    {
      "lesson": "",
      "suggested_rule_update": "",
      "confidence_score": 0.0
    }
  ],
  "no_change_reason": ""
}
```

## Knowledge Packet Construction

The prompt quality depends heavily on giving the model the right context without stuffing the prompt.

For each incoming email, build a `KnowledgePacket` like this:

```json
{
  "user_profile": {
    "current_role_summary": "",
    "active_responsibilities": [],
    "current_goals": [],
    "decision_boundaries": []
  },
  "sender_context": {
    "person_record": "",
    "role": "",
    "relationship": "",
    "interaction_guidance": "",
    "recent_decision_patterns": []
  },
  "project_context": [
    {
      "project_name": "",
      "summary": "",
      "status": "",
      "open_issues": "",
      "open_todos": "",
      "people": "",
      "response_guidance": "",
      "unknowns": ""
    }
  ],
  "voice_rules": [],
  "classification_rules": [],
  "recent_related_email_decisions": []
}
```

Keep each packet concise:

- Profile summary: 500-1000 words max.
- Each project context: 200-400 words.
- Each person context: 100-250 words.
- Voice rules: 10-25 short rules.
- Recent decisions: last 3-5 relevant examples.

If the packet exceeds the prompt limit, prioritize:

1. Sender's Person Memory.
2. Directly matched Project Memory.
3. Active Voice And Drafting Rules.
4. Current Profile Memory.
5. Similar recent Email Decision Log rows.

## Memory Update Policy

Use these rules across all flows:

- Auto-apply only low-risk, explicit, high-confidence facts.
- Create proposals for anything inferred, sensitive, ambiguous, stale, or conflicting.
- Never overwrite a high-confidence human-confirmed record with lower-confidence extracted data.
- Keep source references for every update.
- Add unknown placeholders when details are missing but important.
- Supersede stale facts instead of silently deleting them.
- Include memory changes and proposals in each digest/control email.

Recommended auto-apply examples:

- A resume says the user owns a specific area of responsibility.
- A sent email repeatedly shows the user prefers short direct replies.
- A project status email from an established project owner explicitly says "Launch moved to June 12."

Recommended proposal-only examples:

- A sender implies another person owns a task but does not say it directly.
- A message references performance, HR, compensation, security, legal, customer escalation, or confidential data.
- A received email asks for approval or decision.
- Two sources disagree.

## Classification Calibration

Before enabling moves or drafts:

1. Run `EM10` in log-only mode for at least 3 business days.
2. Review at least 50 Email Decision Log rows.
3. Mark the correct bucket manually in Reviewer Notes or a temporary column.
4. Identify false positives:
   - messages incorrectly drafted
   - messages incorrectly moved out of Inbox
   - important messages treated as Digest
   - sensitive messages not sent to Needs My Judgment
5. Adjust Classification Rules and thresholds.
6. Enable folder moves before draft creation.
7. Enable drafts only after Needs Reply precision is acceptable.

Aim for high precision, not high automation percentage. A useful first POC may automate only 20-40% of mail safely.

## Handling The Six Buckets

| Bucket | Meaning | Phase 0 action |
| --- | --- | --- |
| Needs Reply | User likely should respond | Create draft only after calibration; otherwise log/category |
| Read Later | Important but likely no reply | Move to Read Later when confidence is high |
| Drafts to Finish | Existing draft or incomplete response needs user attention | Include in digest; do not move incoming mail unless explicit |
| Needs My Judgment | Ambiguous, sensitive, high-impact, or low confidence | Move/category for direct user review |
| Digest | Informational and low-risk | Move to Digest and include summary |
| Auto-Junk | Very low-value automated/promotional mail | Move to Auto-Junk only at very high confidence; never delete |

## Folder And Draft Safety Rules

Hard rules:

- Never send automatically.
- Never delete automatically.
- Never draft for high-risk sensitive content unless a human explicitly approves the case.
- Never mark a message as handled just because a draft was created.
- Never move a message if Graph or Outlook returns an error; log the error and leave it in Inbox.
- When in doubt, use Needs My Judgment.

Recommended visible markings:

- Original email gets category `AI: Needs Reply` when a draft is created.
- Draft gets category `AI: Draft Created`.
- Moved digest mail gets category `AI: Digest`.
- Log-only mail gets category `AI: Log Only` if you want visible validation.

## DLP And Compliance Notes

Microsoft 365 Copilot and Copilot Studio operate within Microsoft 365 and Power Platform governance, but you should still design with least privilege and human review.

Important constraints:

- Microsoft 365 Copilot honors Microsoft 365 permissions, sensitivity labels, retention, audit, and Purview controls, but your flows still need their own safe handling rules.
- Power Platform DLP policies can block connector combinations or Copilot Studio agent publishing.
- DLP for Microsoft 365 Copilot and Copilot Chat can use policy locations and sensitivity label conditions, but your POC should not rely on DLP as the only safety layer.
- Do not store raw full email bodies in Dataverse unless your org approves it. Store concise summaries, evidence excerpts, and source metadata.
- Treat sensitivity labels, HR/legal/security topics, and confidential indicators as automatic Needs My Judgment unless explicitly configured otherwise.

## Maintenance For A Novice User

The novice-friendly control surface is the **Email Memory Console** model-driven app.

Weekly review:

- Open **Pending Memory Review**.
- Accept, reject, or edit proposals.
- Review **People With Unknowns** and fill missing roles or preferences.
- Review **Active Projects** and update status, blockers, todos, and response guidance.
- Review **Low Confidence Decisions** and correct bad routing patterns.
- Update Runtime Config thresholds as confidence improves.

Monthly review:

- Supersede stale project facts.
- Merge duplicate Person Memory records.
- Tighten Classification Rules.
- Review Voice And Drafting Rules against actual sent mail.
- Confirm DLP and connector policies still allow the flow.

## Implementation Checklist

Phase 0 infrastructure:

- [ ] Create `Email Copilot POC` Power Platform solution.
- [ ] Create Dataverse tables.
- [ ] Enable table and column auditing.
- [ ] Enable Dataverse search and configure Quick Find views.
- [ ] Build Email Memory Console model-driven app.
- [ ] Create Outlook folders.
- [ ] Create Outlook categories.
- [ ] Confirm DLP policy allows required connectors.
- [ ] Confirm Graph call path and permissions.

Bootstrap:

- [ ] Upload resume, goals, reviews, role docs, and project docs to Source Documents.
- [ ] Run `EM00 - Bootstrap Source Documents`.
- [ ] Review the bootstrap summary.
- [ ] Run `EM01 - Bootstrap Email History` for Sent Items, 90 days.
- [ ] Review voice, profile, people, and project memory.
- [ ] Run `EM01` for Inbox, 90 days.
- [ ] Add Archive/project folders only after reviewing first results.

Classifier:

- [ ] Build `EM10 - Incoming Email Classifier`.
- [ ] Run with `DryRun=true`, `AllowFolderMoves=false`, `AllowDraftCreation=false`.
- [ ] Review 50+ classifications.
- [ ] Adjust rules and thresholds.
- [ ] Enable folder moves for Digest, Read Later, and Auto-Junk.
- [ ] Enable draft creation for high-confidence Needs Reply.

Daily operation:

- [ ] Build `EM20 - Digest and Control Email`.
- [ ] Confirm digest arrives at 08:00, 12:00, and 16:00.
- [ ] Confirm memory changes are summarized.
- [ ] Build `EM30 - Draft Edit Learning`.
- [ ] Review draft-learning proposals weekly.

## Troubleshooting

If the agent ignores knowledge:

- Confirm Dataverse search is enabled.
- Confirm table Quick Find columns include the important text fields.
- Confirm Copilot Studio knowledge source descriptions are specific.
- Re-add or refresh the Dataverse knowledge source if fields were changed before indexing.
- Test with a direct question referencing a known record.

If flows are blocked:

- Check Power Platform DLP policy.
- Confirm all connectors used by a single flow are allowed together.
- Confirm the environment has Dataverse.
- Confirm the account has permission to read and write the Dataverse tables.

If Graph message IDs stop matching:

- Use `Prefer: IdType="ImmutableId"`.
- Store internet message ID and conversation ID as secondary keys.
- Log old and new message IDs after moves.

If drafts are too bold:

- Raise draft thresholds.
- Add more Voice And Drafting Rules.
- Add project-specific response guidance.
- Force external or sensitive mail to Needs My Judgment.
- Add a rule: "When asked for a decision without explicit user position, acknowledge and defer."

If the knowledge base gets bloated:

- Keep current summaries concise.
- Move stale details to Status Notes or superseded records.
- Store facts, not transcripts.
- Use source references instead of copied email text.
- Merge duplicate project/person records weekly during POC.

## Source Links

Microsoft documentation used for this design:

- Copilot Studio knowledge sources summary: https://learn.microsoft.com/en-us/microsoft-copilot-studio/nlu-boost-conversations
- Add Dataverse tables as Copilot Studio knowledge: https://learn.microsoft.com/en-us/microsoft-copilot-studio/knowledge-add-dataverse
- Copilot Studio prompt node with structured output: https://learn.microsoft.com/en-us/microsoft-copilot-studio/prompt-node-workflow
- Copilot Studio high-quality generative instructions: https://learn.microsoft.com/en-us/microsoft-copilot-studio/guidance/generative-mode-guidance
- Power Automate triggers and Outlook email trigger: https://learn.microsoft.com/en-us/power-automate/triggers-introduction
- Office 365 Outlook connector reference: https://learn.microsoft.com/en-au/connectors/office365/
- Microsoft Graph `createReply`: https://learn.microsoft.com/en-us/graph/api/message-createreply?view=graph-rest-1.0
- Microsoft Graph message move: https://learn.microsoft.com/en-us/graph/api/message-move?view=graph-rest-1.0
- Microsoft Graph message delta query: https://learn.microsoft.com/en-us/graph/delta-query-messages
- Microsoft Graph immutable Outlook IDs: https://learn.microsoft.com/en-gb/graph/outlook-immutable-id
- Dataverse auditing: https://learn.microsoft.com/en-us/power-platform/admin/manage-dataverse-auditing
- Dataverse search configuration: https://learn.microsoft.com/en-us/power-platform/admin/configure-relevance-search-organization
- Model-driven app creation: https://learn.microsoft.com/en-us/power-apps/maker/model-driven-apps/create-a-model-driven-app
- Model-driven views: https://learn.microsoft.com/en-us/power-apps/maker/model-driven-apps/create-edit-views
- Power Platform environment variables: https://learn.microsoft.com/en-us/power-automate/environment-variables
- Power Platform DLP strategy: https://learn.microsoft.com/en-us/power-platform/guidance/adoption/dlp-strategy
- Copilot Studio data policies: https://learn.microsoft.com/en-us/microsoft-copilot-studio/admin-data-loss-prevention
- Microsoft 365 Copilot data protection and auditing: https://learn.microsoft.com/en-us/copilot/microsoft-365/microsoft-365-copilot-architecture-data-protection-auditing
- Microsoft Purview DLP for Microsoft 365 Copilot and Copilot Chat: https://learn.microsoft.com/purview/dlp-microsoft365-copilot-location-learn-about
- Work IQ overview: https://learn.microsoft.com/en-us/microsoft-365/copilot/extensibility/work-iq
