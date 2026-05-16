# Projects Index

> Last updated: 2026-05-16 by me
>
> Master routing table. The agent uses this to assign project tags on incoming email.
> Bootstrap discovers candidate projects from sent and received mail; high-frequency phrases become candidate entries with [c=...] and [REVIEW] tags.

## Active projects

| Short ID  | Full name | Status | My role | File                 |
| --------- | --------- | ------ | ------- | -------------------- |
| {shortid} | {name}    | active | {role}  | project-{shortid}.md |

## Wound-down / archived (kept for history, not routed to)

| Short ID | Full name | Wound down | File |
| -------- | --------- | ---------- | ---- |

## Routing keywords

Map each shortid to comma-separated keywords. The agent matches subject + body case-insensitively.

- {shortid}: {keyword1}, {keyword2}, {keyword3}

## VIP escalation

Any active project marked `priority=critical` in its file gets bumped from read-only-important to reply-needed even when I'm only CC'd.
