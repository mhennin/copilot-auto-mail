# Voice Guide — bootstrap additions for Jane

> This is what a real `## Observed patterns (bootstrap)` section looks like after Flow 0 runs against Jane's recent sent mail sample. The agent appended this to `/30-Style/voice-and-tone.md` under that heading. Jane reviews and integrates worthwhile patterns into the main "Phrases I use" section, then deletes the bootstrap block.

## Observed patterns (bootstrap)

Generated 2026-04-12 from 312 recent sent emails.

### Top 5 openings (by frequency)

1. "Quick one on {topic}—" (47 occurrences)
2. "Following up on {topic}." (38 occurrences)
3. "Thanks for the {fast turnaround / heads-up / context}—" (29 occurrences)
4. "Two things on this:" (22 occurrences)
5. "Short answer: {answer}. Longer version below." (18 occurrences)

### Top 5 closings (by frequency)

1. "Will follow up by {date}." (41 occurrences)
2. "Let me know if I'm missing context." (37 occurrences)
3. "Happy to chat live if easier." (31 occurrences)
4. "Thanks for thinking of me." (24 occurrences)
5. "Appreciate it." (19 occurrences)

### Average lengths

- Replies to peers: 4.2 sentences (median 3)
- Replies to Marcus: 2.8 sentences (median 3)
- Replies to external customers: 5.7 sentences (median 5)
- Cold-outreach declines: 2.1 sentences (median 2)

### Distinctive vocabulary you use (vs. typical PM corpus)

- "tradeoff" (used 34 times — high frequency)
- "scoped-down" / "scope down" (12 times)
- "real deliverable" (8 times — often when pushing back on deadlines)
- "data-first" (6 times — used when explaining your communication preference)

### Words I never saw you use (proposed for "Phrases I never use")

- "circle back" (0 occurrences in 312 emails) [c=0.95]
- "touch base" (0 occurrences) [c=0.95]
- "low-hanging fruit" (0 occurrences) [c=0.92]
- "synergy" (0 occurrences) [c=0.92]
- "moving forward" (1 occurrence in a forwarded mail; not yours) [c=0.85]

### Worked examples — 5 representative sent emails

(Each ~80-150 words, anonymized with {placeholders} — picked because they fit a scenario in the existing "Worked examples" section.)

**Best example of a status update to leadership (matched 9 similar in sample):**

```text
Hi Marcus,

Quick Atlas update.

**Status:** at risk
**Headline:** Adyen integration retry logic is failing under burst load — Wei has a fix in progress, ETA Thursday.
**This week:** finished merchant 4 onboarding, ran usability test on dashboard MVP (4 of 4 merchants liked the list-first view).
**Next week:** ship Adyen fix, kick off merchant 5 onboarding, draft pilot success-criteria one-pager.
**Asks:** none right now; will need your sign-off on success criteria by 2026-04-22.

Full detail in the weekly status doc. Happy to discuss live if useful.

Thanks,
Jane
```

[REVIEW: integrate this into worked examples, or keep current generic example? Yours is better.]

**Best example of pushing back on a deadline (matched 6 similar):**

```text
Hi Wei,

Thanks for the heads-up on the 2026-04-22 target for the Adyen rework. To do this well I'd need a load-test environment that matches production traffic patterns, which puts a real deliverable closer to 2026-05-01.

If 2026-04-22 is fixed, I can produce a scoped-down version that handles the 95th-percentile case by then, but want to flag the tradeoff rather than miss it quietly.

What works better on your side?

Thanks,
Jane
```

[REVIEW: this matches your existing "Pushing back on a deadline" template almost exactly — confirm we can replace the generic version with yours.]
