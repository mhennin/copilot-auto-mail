# auto-email Knowledge Base

This is the grounding library for the auto-email agent. Day one uses it for triage, draft creation, and memory learning. Some files are updated by automated flows through controlled proposal rules.

## File Layout

```text
/Knowledge/
  /00-Identity/        - who I am, what I own, what matters now
    _config.md         - required literal values; fill before bootstrap
    _interview.md      - 5-minute onboarding interview
    me.md
    responsibilities.md  - includes ## Current Goals
  /10-Projects/        - active and archived projects (populate top 2-3 at onboarding)
  /20-People/          - contacts I work with regularly (minimal at Day One; auto-learned)
  /30-Style/           - how I write
    voice-and-tone.md  - voice patterns + tone-by-audience fallback
  /40-Operations/      - rules and conventions, read first
    conventions.md     - tag syntax, thresholds, write rules
    triage-and-routing.md  - rules, categories, folder routing, do-not-auto-reply suppression
  /_bootstrap-inputs/  - resume, reviews, goals, and pending docs
    examples/          - fictional reference knowledge base
    pending/           - drop new docs here for Flow 3 nightly ingestion
    processed/         - Flow 3 archives processed docs by date
  /phase2/             - files reactivated when you turn on Phase 2 features
```

The live proposal queue is the `PendingProposals` SharePoint list created in [SETUP.md](../SETUP.md).

## Read Order

The classifier grounds against these in priority order:

1. `/40-Operations/conventions.md` - tag syntax, thresholds, write rules
2. `/40-Operations/triage-and-routing.md` - classification rules, category slugs, folder routing, drafting suppression
3. `/00-Identity/_config.md` - literal identity and domain bindings
4. `/00-Identity/*` - role, responsibilities (incl. current goals)
5. `/30-Style/voice-and-tone.md` - voice patterns + audience tone fallback
6. sender lookup in `/20-People/`
7. project keyword lookup in `/10-Projects/`

## Day-One Feedback Surfaces

- **Daily control email** - one 08:00 email with digest summaries, memory changes, pending proposals, draft warnings, and health checks.
- **PendingProposals list** - set queued memory changes to `accepted`, `edited`, or `rejected`; Flow 3 applies accepted/edited rows overnight.
- **Manual Outlook categories** - apply `AI: opt-out` to pause the assistant on a thread, or use `[noai]` in a subject.
- **BlackList list** - add an address or domain manually to route future mail to Auto-Junk.

## Conventions in One Line Each

- `[c=0.NN]` - agent confidence in an added fact.
- `[REVIEW: question]` - agent is asking for confirmation.
- `[AUTO-YYYY-MM-DD]` - added automatically; safe to audit and prune.
- Source metadata - every automated memory proposal includes message/document source, conversation id, timestamp, and supporting excerpt.
- 1500 word file cap - agent proposes a split when a file exceeds 1300 words.
- Last updated stamp - top of every important file.
- Tunable thresholds - live in [conventions.md](40-Operations/conventions.md#tunable-thresholds) and change only by explicit edit.

## Maintenance Cadence

- **Daily automated:** Flow 1 triages new mail; Flow 3 learns from sent mail, draft edits, and pending docs; Flow 2 sends the daily control email.
- **Daily user action, usually 2-5 minutes:** read the control email, review pending proposals, and handle draft warnings.
- **Monthly manual check, 10 minutes:** prune person-file `Last interactions`, skim `AgentTelemetry` patterns, and adjust thresholds only if behavior clearly warrants it.
- **Quarterly refresh, 1 hour:** refresh the `## Current Goals` section in `responsibilities.md`, rerun Flow 0 bootstrap if your role or projects changed materially, and prune wound-down projects.

## SharePoint Cache Lag

Copilot Studio's SharePoint grounding cache is eventually consistent. Edits to markdown files may take 15 minutes to 48 hours to influence the classifier. For urgent operational changes on day one, use Outlook categories or SharePoint lists such as `BlackList`; those are read directly by flows and are faster than grounded markdown edits.
