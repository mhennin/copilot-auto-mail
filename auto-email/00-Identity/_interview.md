# Identity Interview

> Replaces the cold-start hand-fill of `me.md` and `responsibilities.md` (which now includes current goals). Run this once before bootstrap. Should take ~5 minutes.
>
> How to use: open this file in a Copilot Studio chat session with the `auto-email-interview` agent created during the day-one setup in [SETUP.md](../../SETUP.md). The agent asks the questions in turn, captures your free-text answers, then writes drafts of the two identity files with `[c=...]` and `[REVIEW]` tags. You then review.

## Questions

### 1. Role basics

- What is your title?
- What team or department?
- Who do you report to (name + title)?
- Do you have direct reports? If so, how many and who?
- How long have you been in this role?

### 2. Charter in your own words

In 2-3 sentences, what are you responsible for? Imagine you're explaining your job to a new colleague.

### 3. Decision rights

- What decisions can you make unilaterally (no approval needed)?
- What do you escalate to your manager?
- What is explicitly _not_ yours — things that get routed to you but shouldn't?

### 4. How you're measured

- What are your top 3 KPIs, OKRs, or goal categories for this quarter? (One-line each.)
- What signals would leadership see if you were _struggling_ this quarter?

### 5. This quarter's priorities

- What are the top 3 things you need to ship or move forward by end of quarter?
- What are you actively _deprioritizing_ (saying no to)?
- What are 3-5 "urgent for me" trigger words beyond the obvious ("blocked", "incident") — domain-specific phrases that should always get my attention?

### 6. Operating rhythm

- What recurring meetings do you _run_?
- What recurring deliverables do you owe (status reports, reviews, etc.) and on what cadence?
- What hours do you not check email?

### 7. Default reply style

- Short / medium / detailed? (Pick one as default.)
- What's your acknowledgement window — how fast do you typically reply to a peer? to leadership? to a customer?

### 8. The "always mine" list

List 3-8 topics, vendors, or workstreams where you want to be looped in _even if you're only CC'd_. Examples:

- "Anything mentioning {product or project name}"
- "Budget requests over $X"
- "Vendor: {Vendor Name}"
- "Customer escalations from {tier}"

### 9. The "not mine" list

List 2-5 topics that get sent to you but should be redirected. Examples:

- "HR matters → redirect to {HRBP name}"
- "Legal review → redirect to {Legal contact}"
- "Tooling questions about {system} → redirect to {team}"

### 10. People radar

Name your top 5-10 most important working relationships (manager, key peers, top reports, key customers). For each: name, relationship type, and a one-line "what they care about" if you know it.

## What happens with your answers

The interview agent returns JSON:

```json
{
  "me_md_draft": "...",
  "responsibilities_md_draft": "...",
  "people_seed": [...],
  "review_questions": [
    "Confirm your title is exactly as I wrote it",
    "I assumed your tenure is 2 years — correct?"
  ]
}
```

`responsibilities_md_draft` includes the `## Current Goals` section (top 3 priorities, deprioritizations, trigger words, capacity check). Power Automate writes the two drafts to `/00-Identity/` with `[c=0.8]` tags (interview answers are high-confidence) and `[REVIEW: ...]` tags for every field I couldn't fully resolve. The `people_seed` becomes pre-filled person files in `/20-People/`.

You then review the two identity files and resolve the highest-impact `[REVIEW]` tags. Flow 0 bootstrap runs after and uses the interview-populated files as its anchor.

Net result: 5 minutes of conversation replaces 30+ minutes of staring at empty templates.
