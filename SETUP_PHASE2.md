# auto-email — Phase 2 Optional Features

> Last updated: 2026-05-16
>
> Build these only after the day-one system in [SETUP.md](SETUP.md) has run successfully in shadow mode and then full mode. Phase 2 adds convenience and deeper feedback loops; none of it is required for the assistant to triage, draft, and learn.

## When to Start Phase 2

Start Phase 2 only after:

- at least 50 real messages or 5 business days have run through Flow 1
- no critical messages were incorrectly archived or sent to Auto-Junk
- the daily control email is useful and readable
- `PendingProposals` is not piling up
- AI-created drafts are safe and are improving from memory updates

## Optional Feature Map

| Feature                        | Value                                                                 | Cost             | Build when                                           |
| ------------------------------ | --------------------------------------------------------------------- | ---------------- | ---------------------------------------------------- |
| Waiting on Replies             | Shows sent messages that have not received a response                 | low              | you often chase replies manually                     |
| Reply Reminders                | Lets you BCC reminder addresses like `remind+tomorrow@...`            | medium           | you want explicit follow-up reminders                |
| Snooze Resurfacing             | Moves deferred mail back to Inbox at a chosen time                    | medium           | you already use snooze heavily                       |
| Chat Commands                  | Lets you update memory or operational lists by chat                   | medium           | daily control email is not enough                    |
| Advanced Outlook Quick Actions | One-click block, opt-out, misclassified, VIP, project, voice teaching | high             | you want faster feedback from Outlook                |
| Monthly Threshold Review       | Suggests tuning move/review/auto-apply thresholds                     | medium           | you have enough telemetry to tune                    |
| Reindex Helper                 | Attempts knowledge-source refresh                                     | tenant-dependent | only if your tenant exposes a supported refresh path |
| Base Copilot Instructions      | Makes M365 Copilot aware of the auto-email KB                         | low              | you often ask Copilot about work context             |

## Phase 2 Lists

Create these only for the features you enable.

### `MisclassificationFeedback`

Used by Advanced Outlook Quick Actions and Monthly Threshold Review.

| Column            | Type                                                                                                                   |
| ----------------- | ---------------------------------------------------------------------------------------------------------------------- |
| MessageId         | single line text                                                                                                       |
| ClassifierSaid    | choice: reply-needed, read-only-important, follow-up-needs-fact, follow-up-sensitive, summarize-and-archive, auto-junk |
| UserSaid          | choice: same as ClassifierSaid                                                                                         |
| RuleSlugThatFired | single line text                                                                                                       |
| RationaleTrace    | multi-line text                                                                                                        |
| Timestamp         | date and time                                                                                                          |
| Notes             | multi-line text                                                                                                        |

### `RemindersPending`

Used by Reply Reminders.

| Column          | Type                       |
| --------------- | -------------------------- |
| Title           | single line text — subject |
| MessageId       | single line text           |
| ConversationId  | single line text           |
| Recipient       | single line text           |
| ReminderTimeUtc | date and time              |
| CreatedAt       | date and time              |
| Processed       | yes/no                     |

## Optional Flow 4: Waiting on Replies

Purpose: find sent messages where you appear to be waiting for someone else.

Trigger: recurrence, weekly Monday 09:00 local time.

Actions:

1. Fetch sent mail from the last 14 days.
2. For each sent message, query Graph for later received messages in the same `conversationId` from someone else.
3. If no reply exists, decide whether the sent message looked like it expected a response.
4. Exclude broadcast mail, no-reply senders, calendar replies, newsletters, and FYI-only messages.
5. Add candidates to the next daily control email under `Waiting on Replies`; do not send a separate email.

Validation:

- a sent message with a question and no reply appears in the control email
- FYI-only sent messages are ignored
- a conversation with a later reply is ignored

## Optional Flow 5: Reply Reminders

Purpose: let you create explicit response reminders from sent mail.

Trigger: `When a new email is sent`.

Actions:

1. Check BCC recipients for `remind+{when}@{tenant}.onmicrosoft.com`.
2. Parse `{when}` values such as `tomorrow`, `nextweek`, or `2026-06-01`.
3. Create a `RemindersPending` row.
4. A scheduled checker runs every 15 minutes.
5. If the reminder time has passed and no reply arrived in the conversation, add the item to the next daily control email.

Validation:

- `remind+tomorrow@...` creates a reminder row
- reminder suppresses itself when a reply arrives
- overdue reminder appears in the control email

## Optional Flow 6: Snooze Resurfacing

Purpose: temporarily defer mail and return it to the Inbox later.

Additional setup:

- Outlook folder: `Snoozed`
- Outlook category: `AI: snooze`
- Optional category: `AI: snoozed-resurfaced`
- environment variable: `SnoozedFolderId`

Actions:

1. User applies the `AI: snooze` category and sets a `snoozeUntilUtc` extended property through an Outlook quick action or manual flow.
2. Flow runs every 15 minutes.
3. It checks messages in `Snoozed`.
4. If `snoozeUntilUtc <= utcNow()`, move message to Inbox and apply `AI: snoozed-resurfaced`.
5. Flow 1 classifies the resurfaced message normally.

Validation:

- snoozed message leaves Inbox
- message returns to Inbox after the chosen time
- resurfaced message is classified normally

## Optional Flow 7: Monthly Threshold Review

Purpose: suggest threshold or rule changes from real feedback.

Trigger: recurrence, first day of each month at 06:00 local time.

Actions:

1. Summarize `AgentTelemetry` for the prior 30 days.
2. Summarize `MisclassificationFeedback` if enabled.
3. Call a `auto-email-threshold-review` agent with the summarized data.
4. Add suggestions to the next daily control email under `Monthly Review`.
5. Never auto-apply threshold or rule changes.

Validation:

- suggestions are explainable and include the metric that triggered them
- no markdown files are edited automatically
- user can accept by editing `conventions.md` or `triage-and-routing.md`

## Optional Flow 8: Proposal Expiration

Purpose: keep `PendingProposals` bounded if the queue gets ignored.

Additional setup:

- Add `expired` to the `PendingProposals.Status` choices.
- Add `ExpiresAt` as a date and time column.

Trigger: recurrence, daily 02:00 local time.

Actions:

1. Find pending proposals whose `ExpiresAt <= utcNow()`.
2. Set `Status=expired`.
3. Log an `AgentTelemetry` row.
4. Include the count in the daily control email.

Validation:

- expired proposals no longer appear in the active review section
- telemetry records how many expired

## Optional Flow 9: Chat Commands

Purpose: let you update operational state or queue memory proposals without opening SharePoint.

Agent: `auto-email-chat`.

Canonical commands:

| Intent               | Command                                     | Effect                            |
| -------------------- | ------------------------------------------- | --------------------------------- | ------------------------------- | ------------------------ |
| Block sender         | `block sender {address-or-domain}`          | create `BlackList` row            |
| Unblock sender       | `unblock sender {address-or-domain}`        | remove `BlackList` row            |
| Pause thread         | `pause thread {conversation-id-or-subject}` | apply `AI: opt-out` to the thread |
| Mark VIP             | `mark vip {email-or-name}`                  | queue person-file proposal        |
| Wind down project    | `wind down project {shortid}`               | queue project status proposal     |
| Set project priority | `set project {shortid} priority {standard   | critical}`                        | queue project priority proposal |
| Show metrics         | `show metrics {today                        | this-week                         | this-month}`                    | return telemetry summary |
| Pending count        | `pending count`                             | return unresolved proposal count  |

Rules:

- Chat never sends email.
- Chat never edits markdown directly.
- Knowledge changes go to `PendingProposals`.
- Operational list changes such as `BlackList` can be immediate.

Validation:

- command creates the expected list row or pending proposal
- chat response cites what changed
- telemetry records `Source=chat`

## Optional Flow 10: Advanced Outlook Quick Actions

Purpose: make high-frequency corrections one click from Outlook.

Recommended order:

1. Mark Misclassified
2. Block Sender
3. Pause AI on Thread
4. Assign to Project
5. Mark VIP / Unmark VIP
6. Teach Voice Pattern
7. Snooze Until, if Snooze Resurfacing is enabled

Implementation options:

- Outlook add-in, most reliable across Outlook desktop, web, and mobile.
- Power Automate HTTP webhooks, if your Outlook build can pass the selected message id reliably.
- Manual category-triggered flows, lower fidelity but easier for some tenants.

Validation:

- selected message id belongs to the current user before any action runs
- each action returns success or a clear error
- telemetry records the action
- no action uses `Mail.Send`

## Optional Flow 11: Reindex Helper

Purpose: attempt to refresh Copilot Studio knowledge sources after structural edits.

Build this only after verifying your tenant exposes a supported knowledge-source refresh action. If no supported action exists, keep this out of the system and rely on the documented SharePoint grounding delay.

Validation:

- test in a non-critical agent first
- confirmation email states what was triggered and that freshness is not guaranteed
- failure is logged but does not block triage

## Optional: Base Copilot Instructions

Purpose: let regular M365 Copilot know that the auto-email SharePoint library exists.

Paste this into M365 Copilot custom instructions after day one is stable:

```text
When I ask about my work, projects, people, or email wording, first check my private auto-email SharePoint library. Match my voice from /Knowledge/30-Style/voice-and-tone.md, respect "Phrases I never use", and cite the relevant knowledge file paths. If I tell you something new that should be remembered, suggest a PendingProposals update rather than silently editing files.
```

Validation:

- Copilot cites auto-email knowledge files when asked about projects or people
- Copilot does not claim to edit the knowledge base directly

## Phase 2 Files to Reactivate

These KB files were moved to `/Knowledge/phase2/` during Day-One consolidation. Restore them to their original locations when you enable the matching feature.

| File                            | Restore to                            | Enable when                                              |
| ------------------------------- | ------------------------------------- | -------------------------------------------------------- |
| `phase2/accomplishments-log.md` | `/00-Identity/accomplishments-log.md` | Performance-review or recommendation drafts need context |

Also: populate `/20-People/person-*.md` files for top relationships (Flow 0 and Flow 3 will have proposed some via `PendingProposals`; review and accept). Flow 9 (Chat Commands) and Flow 10 (Advanced Outlook Quick Actions) are documented in their own sections below; no KB files need restoration for those.

## Phase 2 Validation Pack

Move these checks out of day-one validation and run only when the matching feature is enabled:

- Waiting on Replies: sent question with no reply appears in daily control email
- Reply Reminders: reminder address creates a reminder and suppresses if reply arrives
- Snooze Resurfacing: snoozed message returns to Inbox after `snoozeUntilUtc`
- Chat Commands: chat writes only operational lists or `PendingProposals`
- Advanced Outlook Quick Actions: webhooks/add-in actions validate message ownership and log telemetry
- Monthly Threshold Review: suggestions are review-only and never auto-applied
- Reindex Helper: tenant support is verified before enabling
- Base Copilot Instructions: answers cite relevant auto-email paths and do not make silent edits
