# Tone By Audience — Jane's populated table

> This is what the `## Tone by audience` section of `/30-Style/voice-and-tone.md` looks like after Flow 0 ran against Jane's sent mail. Rows refined from her actual patterns. The fallback note at the top stays — even with this populated, per-person tone in `/20-People/person-*.md` wins for senders that have files.

| Audience             | Tone                 | Length    | Greeting      | Closing          | Notes                                                       |
| -------------------- | -------------------- | --------- | ------------- | ---------------- | ----------------------------------------------------------- |
| My manager (Marcus)  | terse, data-first    | 2-3 sent. | "Hi Marcus,"  | "Thanks, Jane"   | Ask in first sentence. Numbers > adjectives.                |
| Leadership (VP+)     | formal, concise      | 3-5 sent. | "Hi {first}," | "Best, Jane Doe" | TL;DR at top. No "circling back" / "touching base."         |
| Peers on my pod      | conversational, warm | 3-5 sent. | "Hi {first}," | "Thanks, Jane"   | Light humor OK. Direct asks are fine.                       |
| Direct report (Alex) | warm, coaching       | 4-6 sent. | "Hi Alex,"    | "—J"             | Coaching tone for issues. End with question, not directive. |
| Cross-org PMs        | collegial, decisive  | 3-4 sent. | "Hi {first}," | "Thanks, Jane"   | Avoid "let me know what you think" — be specific.           |
| Engineering          | technical, specific  | 4-6 sent. | "Hi {first}," | "Thanks, Jane"   | Reference Jira ticket id. Acknowledge tradeoffs explicitly. |
| Customers (merchant) | plain, no jargon     | 5-8 sent. | "Hi {first}," | "Best, Jane Doe" | Spell out internal acronyms. Confirm next step.             |
| Vendors              | brief, professional  | 2-4 sent. | "Hi {first}," | "Thanks, Jane"   | No commitments without Marcus review.                       |
| Cold outreach reply  | polite, decisive     | 2 sent.   | "Hi {first}," | "Best, Jane"     | Decline or defer; never ghost.                              |

## Audience classification heuristic

(Same as the template, refined by Jane's bootstrap.)

1. Match in `/20-People/_index.md` with explicit `relationship_type` → use that.
2. Email domain matches `acme.com` → internal.
3. Microsoft People knowledge source manager/report relationship → leadership / report.
4. Title in email signature contains "VP", "Director", "Chief", "President" → leadership.
5. Sender appears in past sent-mail recipients with audience class labeled in Flow 0 → use learned class.
6. Default for unknown: external_unknown — use cold-outreach row.
