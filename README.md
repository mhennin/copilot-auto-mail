# auto-email

A Microsoft 365 Copilot Enterprise email assistant that triages incoming mail, drafts replies (never sends), and builds an auditable memory of your work — all running inside your tenant on SharePoint, Power Automate, and Copilot Studio.

## What it does

- **Classifies** every incoming message into one of six buckets (Needs Reply, Read Later, Drafts to Finish, Needs My Judgment, Digest, Auto-Junk).
- **Drafts replies** for reply-worthy mail using Graph `createReply` — drafts land in your Drafts folder for review and never send automatically.
- **Routes low-risk mail** out of the Inbox after a shadow-mode validation period.
- **Learns from day one** by proposing memory updates from incoming mail, sent mail, your draft edits, and bootstrap documents (resume, goals, reviews). Every proposal carries source metadata and a confidence tag; uncertain ones queue for review.
- **Sends one daily control email** at 08:00 with digest summaries, memory changes, pending proposals, draft warnings, and health metrics.

What it does **not** do on day one: send mail on your behalf, track waiting-on-reply, resurface snoozed mail, accept chat commands. Those live in [SETUP_PHASE2.md](SETUP_PHASE2.md).

## Architecture at a glance

```text
┌─────────────────┐     ┌──────────────────┐     ┌─────────────────────┐
│  Outlook Inbox  │───▶ │  Flow 1: Triage  │───▶ │ auto-email-         │
│  (new email)    │     │  (Power Automate)│     │   classifier        │
└─────────────────┘     └──────────────────┘     │ (Copilot Studio)    │
                                │                 └─────────────────────┘
                                │                          │
                                ▼                          ▼
                  ┌──────────────────────────┐   ┌──────────────────────┐
                  │ Outlook categories +     │   │ SharePoint KB        │
                  │ folder routing + draft   │◀──│ (Knowledge library)  │
                  │ in Drafts folder         │   │                      │
                  └──────────────────────────┘   └──────────────────────┘
                                │                          ▲
                                ▼                          │
                  ┌──────────────────────────┐   ┌──────────────────────┐
                  │ SharePoint lists:        │   │ Flow 3: Nightly      │
                  │  DigestQueue             │──▶│   memory learning    │
                  │  PendingProposals        │   │ (from sent mail +    │
                  │  AgentTelemetry          │   │  draft edits)        │
                  │  DraftAudit              │   └──────────────────────┘
                  │  BlackList               │
                  └──────────────────────────┘
                                │
                                ▼
                  ┌──────────────────────────┐
                  │ Flow 2: 08:00 daily      │
                  │  control email           │
                  └──────────────────────────┘
```

Five Copilot Studio agents — `auto-email-classifier`, `auto-email-bootstrap`, `auto-email-memory-extractor`, `auto-email-control-composer`, `auto-email-interview` — ground against the SharePoint Knowledge library, your mailbox, and the People graph.

## Repository layout

```text
auto-email/                    Knowledge base (uploaded to SharePoint as /Knowledge)
  00-Identity/                 _config.md, me.md, responsibilities.md, _interview.md
  10-Projects/                 active and archived projects
  20-People/                   contacts (auto-learned from sent mail)
  30-Style/                    voice-and-tone.md
  40-Operations/               conventions.md, triage-and-routing.md
  50-Memory-Inbox/             scratch space the agent appends to
  _bootstrap-inputs/           resume, goals, reviews; pending/ feeds Flow 3
  phase2/                      files reactivated when Phase 2 features turn on
prompts/
  auto-email-classifier.txt    paste into the auto-email-classifier agent
tools/                         provisioning scripts (see "Setup" below)
SETUP.md                       day-one build guide (automated + manual fallback)
SETUP_PHASE2.md                optional convenience features
VALIDATION.md                  classifier smoke tests; run before SHADOW_MODE=false
```

## Setup

**Recommended path — ~15 minutes plus two manual UI steps:**

```powershell
.\tools\setup.ps1
```

The orchestrator walks six resumable phases (state lives in `tools/provision-state.json`; Ctrl-C is safe):

| # | Phase                      | What it does                                              |
|---|----------------------------|-----------------------------------------------------------|
| 1 | `preflight.ps1`            | verifies PowerShell 7+, exec policy, modules, network     |
| 2 | `init-config.ps1`          | fills the 12 placeholders in `00-Identity/_config.md`     |
| 3 | `provision-sharepoint.ps1` | creates the site, Knowledge library, uploads KB, 5 lists  |
| 4 | `provision-outlook.ps1`    | creates 5 Inbox subfolders + 8 master categories          |
| 5 | `validate-tenant.ps1`      | read-only check of every artifact above                   |
| 6 | `import-flows.ps1`         | imports captured flow templates (skipped on first tenant) |

Two steps have no public API and must be done in the UI between phases 5 and 6:

1. Create one `HTTP with Microsoft Entra ID` connection in Power Automate ([SETUP.md section 6](SETUP.md#6-create-the-graph-connection))
2. Create the five Copilot Studio agents ([SETUP.md section 7](SETUP.md#7-create-copilot-studio-agents))

On the first tenant, Flows 0 through 3 are built by hand following [SETUP.md sections 9-12](SETUP.md#9-flow-0-bootstrap), then captured with `tools/export-flows.ps1` so subsequent tenants can `import-flows.ps1 -PrerequisitesReady`.

**Manual fallback / reference:** every phase has a numbered section in [SETUP.md](SETUP.md). If a script fails it prints which section to complete by hand.

### Prerequisites

- Windows with **PowerShell 7+** (`pwsh`, not Windows PowerShell 5)
- Execution policy `RemoteSigned` or less restrictive: `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`
- A registered PnP Entra app for delegated sign-in (one-time, requires Global Admin):
  ```powershell
  Register-PnPEntraIDAppForInteractiveLogin -ApplicationName 'AutoEmailPnP' `
    -Tenant <yourtenant>.onmicrosoft.com -Interactive
  ```
- M365 Copilot Enterprise license, SharePoint Administrator, the default Power Automate environment
- *Optional* — [Power Platform CLI](https://aka.ms/PowerPlatformCLI) (`winget install Microsoft.PowerPlatformCLI`), only needed for `import-flows.ps1`

Run `.\tools\preflight.ps1` to verify all of the above at once.

## Going live

1. Run [VALIDATION.md](VALIDATION.md) classifier smoke tests until JSON validity is 99%+, category accuracy is 85%+, false reply-needed is under 5%, and zero critical messages have been wrongly archived or junked.
2. Watch at least 50 real messages or 5 business days with `SHADOW_MODE=true`.
3. Flip `SHADOW_MODE=false` in Flow 1.
4. Read the 08:00 control email each morning; resolve pending proposals from the SharePoint list link.

## Daily use

- Read the 08:00 control email
- Set `Status` on rows in the `PendingProposals` list (Flow 3 applies overnight)
- Edit and send AI drafts from Outlook Drafts
- Apply `AI: opt-out` (or `[noai]` in the subject) to pause the assistant on a thread
- Add unwanted senders to the `BlackList` list manually

## Safety properties

- **Mail.Send is never granted.** Drafts use Graph `createReply` and stay in Drafts. SETUP.md sections 6 and 10 enforce this.
- **Private SharePoint site.** `validate-tenant.ps1` fails if "Everyone except external users" or similar broad principals have access.
- **Confidential/protected messages bypass drafting.** They are classified `follow-up-sensitive` and routed for human review only.
- **Memory proposals carry provenance.** Source message id, conversation id, timestamp, and supporting excerpt are required; uncertain proposals queue in `PendingProposals` for review instead of auto-applying.
- **Banner-leak guard.** Drafts are scanned against a banner/warning blacklist before being patched into the draft body.
- **Reserved internal addresses.** Legal, HR, and payroll addresses from `_config.md` are blocked from auto-drafting.

## Phase 2

After day one is stable, [SETUP_PHASE2.md](SETUP_PHASE2.md) adds: Waiting on Replies, Reply Reminders, Snooze Resurfacing, Chat Commands, Advanced Outlook Quick Actions, Monthly Threshold Review, Reindex Helper, and Base Copilot Instructions.

## Repo conventions

- The `tools/setup-manifest.json` file is the single source of truth for lists, columns, folders, categories, agents, flows, and environment variables. Scripts and SETUP.md tables both read from it — `validate-kb.ps1` fails the build if they drift.
- Every script in `tools/` is idempotent and resumable. Re-run freely.
- Status prefixes in script output: `[+]` did something, `[=]` already existed, `[!]` warning, `[X]` failed with a pointer to the matching SETUP.md section.
