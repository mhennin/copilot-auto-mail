# Accomplishments Log

> Last updated: 2026-05-16 by me
>
> Running log of meaningful work delivered. The agent uses this for context in performance-adjacent replies (recommendations, intros, status reports). Also useful for self-reviews.

## How entries are appended (safer than "newest first")

Each entry lives in its own H3 section. The agent **appends** new entries to the end of the file (or to the corresponding monthly H2 section if you organize that way). Newest-vs-oldest is implied by the date in each header, not by file position — this removes the fragile "insert at top" requirement and makes idempotent appends safe.

When the file approaches 1300 words, the agent proposes a split:

- `accomplishments-log.md` → keep current quarter
- `accomplishments/2026-Q1.md`, `accomplishments/2025-Q4.md`, ... → archived quarters

The agent never moves entries across files itself; it only proposes the split structure.

## Entry format

```markdown
### YYYY-MM-DD — {short title}

- What:
- Impact:
- Stakeholders:
- Artifacts:
- Source: {sent-mail / project file / interview / manual} [c=0.NN]
```

## Skills I want recognized

- Skill 1: {one concrete example}
- Skill 2:
- Skill 3:

## Entries

> Append below. Newest at the bottom (sorted by date header).

### YYYY-MM-DD — {short title}

- What:
- Impact:
- Stakeholders:
- Artifacts:
