# People Index

> Last updated: 2026-05-16 by me
>
> **Day-One: intentionally minimal.** Only the VIP table and relationship taxonomy below are needed for Phase 1. Flow 0 seeds the VIP rows from sent-mail recipients; Flow 3 (Nightly Memory Learning) materializes individual `person-*.md` files against [person-TEMPLATE.md](person-TEMPLATE.md) as it learns from your draft edits and sent mail. Per-person detail is Phase 2 unless a relationship needs special handling sooner.

## VIP list

| Email   | Display name | Relationship                                             | VIP    |
| ------- | ------------ | -------------------------------------------------------- | ------ |
| {email} | {name}       | manager / report / peer / customer / vendor / leadership | yes/no |

VIPs trigger `rule_vip_direct` in [triage-and-routing.md](../40-Operations/triage-and-routing.md) — direct mail from them routes to `reply-needed` (unless subject contains `[FYI]` or `[no-action]`).

## Relationship taxonomy

The `relationship_type` value drives audience-tone selection (see "Tone by audience" in [voice-and-tone.md](../30-Style/voice-and-tone.md)):

- **manager**: my direct manager or skip-level
- **report**: someone who reports to me directly
- **peer**: same level, same or adjacent team
- **customer**: external user of what my org produces
- **vendor**: external party I purchase from
- **leadership**: VP+ in my org chart, not in my reporting line
- **other**: doesn't fit above

## Default tone fallbacks (used when sender isn't in detailed files)

- Anyone with VP+ title from my company: leadership row in voice-and-tone.md
- Anyone with @{customerdomain}.com: customer row
- Anyone with @{vendordomain}.com: vendor row
- Unrecognized internal: peers row
- Unrecognized external: cold-outreach row
