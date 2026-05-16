# Bootstrap Inputs

> Drop documents here before running Flow 0. The flow reads everything in this folder and uses it to populate /00-Identity/ files.

## What to drop here

**Recommended first (saves you the most time): run the [identity interview](../00-Identity/_interview.md).** Five minutes of conversation populates the same content the templates ask for, without staring at empty stubs.

**Required (for full identity bootstrap):**

- `resume.pdf` or `resume.docx` — current resume / CV
- `goals.md` or `goals.docx` — current goal-setting documents (annual goals, quarterly OKRs, performance goals)
- `reviews/` — folder of past performance reviews (any number of files, PDF / DOCX / MD all work)

**Optional but improves quality:**

- `job-description.md` — your current job description
- `org-chart-notes.md` — any informal notes about the team structure
- `self-assessment.md` — past self-reviews you've written
- `bio.md` — a professional bio you've written about yourself

## Browse the examples folder first

[`examples/`](examples/) contains a fully-populated fictional knowledge base ("Jane the PM at Acme") so you can see what good looks like before you fill anything out. Skim it before you start — the difference between a vague `{role}` placeholder and concrete prose is the single biggest predictor of draft quality. The bootstrap flow ignores anything under `examples/` by default.

## What the bootstrap will do

1. Read every file in this folder (excluding `examples/` and `processed/`).
2. Cross-reference with sent + received email patterns (capped at ~300 most recent of each — see [SETUP.md](../../SETUP.md)).
3. Populate `/00-Identity/me.md` and `responsibilities.md` (which now includes the `## Current Goals` section) with candidate content.
4. Every inferred fact gets `[c=0.NN]` confidence. Anything below `review_threshold` (0.80) also gets `[REVIEW: specific question]`.
5. Critical facts in `/00-Identity/` get `[REVIEW]` tags **regardless of confidence** (because facts about me are too important to assume silently).
6. If the voice fingerprint finds fewer than 30 representative sent emails for any audience class, the bootstrap pauses that branch and asks you 5 multiple-choice questions instead of producing low-confidence guesses.

## Adding documents after the initial bootstrap

The daily memory housekeeping flow (Flow 3) also picks up new documents dropped into a `pending/` subfolder here. Workflow:

1. Drop a new document (e.g. an updated performance review, a new project brief, an interview transcript) into `/_bootstrap-inputs/pending/`.
2. The nightly Flow 3 ingests it and proposes knowledge-base updates to the `PendingProposals` SharePoint list.
3. After processing, Flow 3 moves the document to `/_bootstrap-inputs/processed/{date}/` so it isn't re-ingested.
4. You see the proposals in the next daily control email.

The template includes `pending/` and `processed/`; recreate them if they are missing before enabling Flow 3.

## Privacy reminder

This folder lives in your private SharePoint site (`auto-email`) where only you have access. The Copilot Studio agent reads it as a knowledge source during bootstrap. After bootstrap is complete and reviewed, you can:

- Move documents to an archive subfolder, OR
- Leave them here for re-runs of the quarterly bootstrap refresh

The bootstrap flow does NOT include these documents in any outbound email or message — they stay inside the SharePoint site. Note that **content inferred** from these documents (e.g. accomplishments, skills, role specifics) will populate `/00-Identity/` files, which are themselves grounded against by the agent and may be referenced in drafts. If a document contains something you don't want in drafts, either remove it from this folder before running Flow 0 or mark the relevant sections of identity files as `[REVIEW]` so you can edit them out.
