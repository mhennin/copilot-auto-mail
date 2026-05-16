# Example: PendingProposals (rendered as markdown)

> The real `PendingProposals` SharePoint list is a queryable table — see the schema in [SETUP.md](../../../SETUP.md). This file shows what a typical queue looks like for Jane after a week of Flow 1 + Flow 3 activity. Use it to calibrate what "normal volume" feels like in the daily control email.

## Queue snapshot — 2026-04-12 Friday morning, 14 items pending

| #   | Target file                            | Section              | Source            | Confidence | Auto-applied? | Summary                                                                                                                                                                                             |
| --- | -------------------------------------- | -------------------- | ----------------- | ---------- | ------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | `/20-People/person-tom-becker.md`      | Last interactions    | sent-mail         | 0.91       | yes           | Tom asked about webhook delivery guarantees on 2026-04-10                                                                                                                                           |
| 2   | `/10-Projects/project-atlas.md`        | Open issues          | received-mail     | 0.83       | no            | "Merchant 2 (Lockheed) flagged latency on sandbox endpoint"                                                                                                                                         |
| 3   | `/20-People/person-wei-zhang.md`       | How they communicate | sent-mail pattern | 0.78       | no            | "Wei prefers Jira ticket links over context paragraphs" [REVIEW: based on 4 emails]                                                                                                                 |
| 4   | `/20-People/person-NEW-priya-shah.md`  | (new file)           | received-mail     | 0.85       | no            | HRBP for Commerce Org. First-time interaction. Propose VIP=no, relationship=other.                                                                                                                  |
| 5   | `/30-Style/voice-and-tone.md`          | Phrases I never use  | draft-edit        | 0.95       | no            | You deleted "circling back" from 2 drafts this week — propose adding to never-use list                                                                                                              |
| 6   | `/10-Projects/project-atlas.md`        | Recent decisions     | sent-mail         | 0.92       | no            | "2026-04-09 — Decision: Adyen retry config bumped from 3 to 5 retries. Rationale: 503 burst tolerance. Made by: Wei (with Jane +1)."                                                                |
| 7   | `/20-People/person-marcus-lee.md`      | Last interactions    | sent-mail         | 0.94       | yes           | "2026-04-11 — Atlas weekly status; Marcus approved deferring multi-currency to GA"                                                                                                                  |
| 8   | `/00-Identity/responsibilities.md`     | Always mine          | sent-mail pattern | 0.72       | no            | [REVIEW] You replied to all 3 emails mentioning vendor "Plaid" this week. Should Plaid be added to "Always mine" vendor list?                                                                       |
| 9   | `/10-Projects/project-atlas.md`        | Status               | telemetry         | 0.65       | no            | [REVIEW] Health was "yellow" — should it shift to "red" given last week's incident?                                                                                                                 |
| 10  | `BlackList` (list, not file)           | (add row)            | manual            | 1.00       | yes           | Sender blocked: `vendor-spam@bigsalesco.com` (manual BlackList row on 2026-04-10)                                                                                                                   |
| 11  | `/10-Projects/_index.md`               | Routing keywords     | bootstrap         | 0.81       | no            | Add "Adyen" as routing keyword for atlas (you mentioned it in 14 Atlas-related emails)                                                                                                              |
| 12  | `/phase2/accomplishments-log.md`       | Entries              | sent-mail         | 0.88       | no            | [REVIEW] "Decided pilot scope of 5 merchants on 2026-04-08" — worth logging as an accomplishment? (Phase 2 file; restore to /00-Identity/ when enabled.)                                            |
| 13  | `/40-Operations/triage-and-routing.md` | (no change)          | telemetry         | 0.70       | no            | [REVIEW] `rule_cold_outreach` misclassified 3 internal-recruiting messages as auto-junk this week. Suggest adding a refinement: internal sender + subject mentions "candidate" → reply-needed.      |
| 14  | `AgentTelemetry`                       | (analysis)           | control-email     | 0.95       | yes           | Summary: 5 manually noted misclassifications this week. Pattern: 3 of 5 were `rule_active_project_match` over-firing on the word "platform" in non-Atlas threads. Recommend tightening the keyword. |

## Triage time estimate

14 items × ~10 sec each = ~2.5 minutes. Auto-applied items (#1, #7, #10, #14) are FYI only — already in place; just glance for surprises.

## What "good" looks like at the end of triage

- Items 1, 6, 7, 10, 11, 14: accept (or ack if already applied)
- Item 2: accept and add to project file
- Items 3, 5, 8, 9, 12, 13: edit before applying (e.g. answer the REVIEW question, then accept)
- Item 4: accept the person file creation
- Goal: queue is empty when you finish the review

If you only have 5 minutes: focus on items where `auto_apply=no` AND target is `/00-Identity/` or `/10-Projects/` — those are highest-leverage. Style/voice-guide items can wait a week.
