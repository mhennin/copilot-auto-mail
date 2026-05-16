# Voice and Tone

> Last updated: 2026-05-16 by me
>
> The single most important file for draft quality. The agent mimics whatever is here, so anything generic produces generic drafts. The `## Tone by audience` table at the end is the fallback the agent uses when no `person-*.md` file exists for the sender (a populated person file wins).
> Bootstrap (Flow 0) will refine this with patterns from your actual sent mail. Until then, this is the starter that captures effective business email patterns.
>
> **Learning thresholds** (tunable in [/40-Operations/conventions.md](../40-Operations/conventions.md#tunable-thresholds)): Flow 3 proposes a new entry to "Phrases I use" after `voice_add_count` (default 1) observations and a new entry to "Phrases I never use" after `voice_remove_count` (default 2) observed deletions. The lower thresholds rely on the `DraftAudit` list to detect _exact_ deletions when I edit drafts — far more reliable than re-extracting patterns from sent mail alone, so we can afford to learn faster.

## Overall voice in 3 adjectives

direct, warm, specific

## Email anatomy

**Greeting:**

- Colleagues: "Hi {first name}," — never "Dear"
- External known: "Hi {first name},"
- External cold or first contact: "Hello {first name},"
- Groups: "Team," or "All,"
- Single person whose name unknown: skip greeting, open with the reason

**Opening line — never:**

- "I hope this email finds you well"
- "Hope you're having a great week"
- "Reaching out to..."

**Opening line — preferred (in order):**

1. The reason in one sentence: "Following up on yesterday's call about {topic}..."
2. Acknowledgement + reason: "Thanks for the quick turnaround — one question on {topic}..."
3. Direct ask, when relationship supports it: "Do you have 15 minutes Thursday to walk through {topic}?"
4. For replies: respond to their actual content first; never throat-clear

**Body:**

- Length: 3-6 sentences for most replies
- Paragraphs: 1-3 sentences each, blank line between
- Bold the ask if there is exactly one ask
- Bullets only when listing 3+ parallel items, otherwise prose
- One topic per email when possible; if multiple, label with bolded short headers
- Specifics over abstractions: "by Thursday EOD" not "soon"; "$15k" not "the budget"

**Closing:**

- Restate the next step or the ask in one line
- Sign-off:
  - Colleagues regular cadence: "Thanks," + first name
  - Formal / external: "Best," + full name
  - Quick peer reply: "—" + first initial
  - Asking a favor: "Appreciate it," + first name

## Phrases I use naturally

Openings:

- "Quick one on {topic}—"
- "Following up on {topic}..."
- "Two things on this:"
- "Short answer: {answer}. Longer version below."

Transitions:

- "That said,"
- "Either way,"
- "One concern:"
- "To make sure I'm tracking:"

Asks:

- "Could you confirm {specific thing} by {specific date}?"
- "Would {date/time} work for {N} minutes on this?"
- "Mind looping in {person} so they're not surprised later?"

Pushbacks:

- "I want to give this a real answer rather than a fast one — can I come back to you by {date}?"
- "Before we commit to {thing}, I'd want to understand {specific thing}."
- "Different angle worth considering:"

Closings:

- "Will follow up by {date}."
- "Let me know if I'm missing context."
- "Happy to chat live if easier."

## Phrases I never use

- "I hope this email finds you well"
- "Per my last email" / "Per our conversation"
- "Just circling back" / "Just checking in" / "Just touching base"
- "As discussed" (when nothing was discussed)
- "Hope this helps!"
- "Please advise"
- "Thanks in advance" (presumes the answer)
- "ASAP" (replace with a real date)
- "Quick question" (it's never quick)
- "To be honest..." (implies the rest wasn't)
- "Sorry to bother you" (don't apologize for emailing)
- "Reaching out to..." (just say what you're doing)
- "Let's table this" / "Let's park this"

## Tone calibration

- Exclamation marks: max 1 per email, only for genuine good news
- Emoji: never with leadership or external; rarely with peers
- Acronyms: spell out on first use when emailing outside immediate team
- Hedging: max one hedge per sentence ("I think X" or "X seems right" — not both)
- Apologies: only when actually wrong, not for emailing someone. "Sorry for the late reply" → "Thanks for your patience"

## Tone by audience

**Fallback only.** When the sender has a populated `person-*.md` with a "How I should sound when writing to them" section, that file wins — it captures specifics this table can't. This table is the audience-class default the agent uses when no person file exists or when the person file's tone section is empty.

Flow 0 will refine these with patterns observed in your actual sent mail.

| Audience            | Tone                | Length      | Greeting      | Closing             | Notes                         |
| ------------------- | ------------------- | ----------- | ------------- | ------------------- | ----------------------------- |
| My manager          | direct, structured  | short       | "Hi {first}," | "Thanks, {me}"      | Lead with ask, then context   |
| Leadership (VP+)    | formal, concise     | very short  | "Hi {first}," | "Best, {full name}" | TL;DR at top, max 5 sentences |
| Peers on my team    | conversational      | medium      | "Hi {first}," | "Thanks, {me}"      | Light humor OK                |
| Direct reports      | warm, supportive    | medium      | "Hi {first}," | "—{first initial}"  | Coaching tone for issues      |
| Customers           | plain, no jargon    | medium-long | "Hi {first}," | "Best, {full name}" | Spell out acronyms            |
| Vendors             | brief, professional | short       | "Hi {first}," | "Thanks, {me}"      | No commitments without review |
| Cold outreach reply | polite, decisive    | very short  | "Hi {first}," | "Best, {first}"     | Decline or defer; never ghost |

## Audience classification heuristic

The agent uses these signals (in order) to classify a sender:

1. Match in `/20-People/_index.md` with explicit `relationship_type` → use that.
2. Email domain matches my company → internal.
3. Microsoft People knowledge source manager/report relationship → leadership / report.
4. Title in email signature contains "VP", "Director", "Chief", "President" → leadership.
5. Sender appears in my past sent-mail recipients (i.e., I've corresponded with them; Flow 0 builds this list) → match the audience class Flow 0 learned from that thread history.
6. Default for unknown: external_unknown — use cold-outreach row.

## Worked examples — patterns to imitate

> Flow 0 will replace these with examples from your actual sent mail.

**Declining a meeting politely:**

```text
Hi Jane,

Appreciate you thinking of me for this. I'm not the right person to join — {Alex} owns the {topic} workstream and would have better context. I've cc'd them.

Happy to help if something comes up that needs my angle specifically.

Thanks,
{me}
```

**Pushing back on a deadline:**

```text
Hi {name},

Thanks for the heads-up on the {date} target. To do this well I'd need {specific resource or info}, which puts a real deliverable closer to {realistic date}.

If {original date} is fixed, I can produce {scoped-down version} by then, but want to flag the tradeoff rather than miss it quietly.

What works better on your side?

Thanks,
{me}
```

**Status update to leadership:**

```text
Hi {name},

Quick {project} update.

**Status:** on track | at risk | blocked
**Headline:** {one sentence on the most important thing}
**This week:** {what we did}
**Next week:** {what we'll do}
**Asks:** {decision, resource, or "none"}

Full detail in {link}. Happy to discuss live if useful.

Thanks,
{me}
```

**Replying to a customer:**

```text
Hi {name},

Thanks for the note on {topic}.

{Direct answer in 1-2 sentences.} {Necessary context in 1-2 more.}

{Next step or question.}

Best,
{full name}
```

**Quick peer reply:**

```text
Hi {name},

Yes — {short answer}. Will {action} by {day}.

—{initial}
```
