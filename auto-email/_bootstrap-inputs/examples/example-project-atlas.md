# Project: Atlas

> Last updated: 2026-04-12 by me
>
> Short ID: `atlas`. Hard cap 1500 words.

## Summary (one paragraph)

Atlas is Acme's next-generation payments-orchestration platform — a single API that lets merchants route transactions across multiple payment processors (Stripe, Adyen, Braintree) with automatic failover. It serves merchants who currently maintain their own integration code for each processor; Atlas reduces their integration burden from 4-6 weeks per processor to a one-time API integration. We're targeting a Q2 pilot with 5 design-partner merchants and a GA launch in Q4.

## Status

- Phase: pilot
- Health: yellow
- Priority: critical
- Last status update: 2026-04-11
- Next milestone: Pilot kick-off with design partners — 2026-05-06, owner: Jane

## My role

- Title on this project: Product lead
- What I decide: feature scope, sequencing, merchant-facing copy, pilot scoping
- What I escalate: contract terms with pilot merchants, pricing model, scope changes to committed roadmap
- Weekly time budget: 20 hours

## Goals

1. Ship pilot to 5 merchants by end of Q2 with full dashboard + 30-day usage tracking
2. Hit 99.5% Atlas-routed transaction success rate during pilot
3. Collect structured feedback from all 5 pilots and synthesize for Q3 GA decision

## Open issues

> Daily ingestion appends here with [AUTO-YYYY-MM-DD] tags.

- [ ] Adyen integration retries fail with HTTP 503 under burst load [c=0.92] [AUTO-2026-04-09]
- [ ] Merchant 3 (Northwind) wants webhook delivery guarantees we don't currently offer [c=0.88] [AUTO-2026-04-10]
- [ ] Dashboard sort-by-volume column doesn't persist across sessions [c=0.95]
- [ ] Pricing model for Atlas not finalized — Marcus + Finance owe a decision by 2026-04-25 [c=0.85] [REVIEW: confirm new deadline after Marcus's reschedule]

## My todos

- [ ] Send pilot kickoff invite with agenda by 2026-04-19
- [ ] Draft pilot success criteria one-pager for Marcus review
- [ ] Schedule weekly checkpoint with each pilot merchant for May/June

## Recent decisions (append-only)

- 2026-04-08 — Decision: defer multi-currency support to GA, not pilot. Rationale: pilot merchants are all USD-only. Made by: Jane (with Marcus +1).
- 2026-03-22 — Decision: choose Braintree as third processor over Worldpay. Rationale: better API documentation, faster sandbox provisioning, sandbox testing already done. Made by: Jane.
- 2026-03-15 — Decision: dashboard MVP includes transaction list + simple filters; defer analytics charts to v2. Rationale: usability test showed merchants want list-view first. Made by: Jane.

## Key people

- Marcus Lee — Director of Payments, my manager, final sign-off on scope changes — `person-marcus-lee.md`
- Wei Zhang — Engineering lead on Atlas, runs the engineering pod — `person-wei-zhang.md`
- Alex Chen — APM, helps me with pilot tracking — `person-alex-chen.md`
- Riya Sharma — Design lead — `person-riya-sharma.md`
- Tom Becker — Pilot merchant: Bay Imports CTO — `person-tom-becker.md`

## Reference materials

- Spec / PRD: SharePoint > Atlas > Atlas PRD v3.2
- Tracking board: Jira project ATLAS
- Channel: `#atlas-pod` (Teams)
- Status doc: SharePoint > Atlas > Weekly Status

## Response templates

**Q: Status request from external stakeholder →**
A: "Atlas is in pilot prep. Public update: kickoff is {date}. Happy to share the pilot success-criteria one-pager — let me know."

**Q: Blocker reported by team member →**
A: "Thanks — flagging this in tomorrow's Atlas weekly. If it's blocking your work today, ping Wei directly and cc me."
