# Identity Config

> Last updated: 2026-05-16 by me
>
> Structured identity binding. The classifier and flows substitute these literal values wherever other knowledge files use placeholders like `{me}`, `{first name}`, `{my-company}`, `{customerdomain}`. Replace every `{REPLACE_ME}` with a real value before running Flow 0.
>
> Why a separate file: voice-and-tone.md, triage-and-routing.md, and template files use placeholder tokens for portability. This file is the single source of truth that resolves them. Bootstrap and triage flows read this BEFORE any other identity file.

## Identity

- `my_email`: {REPLACE_ME:my_email}
- `my_full_name`: {REPLACE_ME:my_full_name}
- `my_first_name`: {REPLACE_ME:my_first_name}
- `my_initial`: {REPLACE_ME:my_initial}
- `my_timezone`: {REPLACE_ME:my_timezone}

## Organization

- `my_company_name`: {REPLACE_ME:my_company_name}
- `my_company_domains`: {REPLACE_ME:my_company_domains}
- `customer_domains`: {REPLACE_ME:customer_domains}
- `vendor_domains`: {REPLACE_ME:vendor_domains}

## Reserved internal addresses (never auto-draft to these)

These are mirrored into the "Sender or domain — never draft" section of `/40-Operations/triage-and-routing.md`. Update both if you change them.

- `internal_legal_address`: {REPLACE_ME:internal_legal_address}
- `internal_hr_address`: {REPLACE_ME:internal_hr_address}
- `internal_payroll_address`: {REPLACE_ME:internal_payroll_address}

## How the classifier uses this

1. Resolve every `{me}` / `{first name}` / `{full name}` / `{my-company}` / `{customerdomain}` / `{vendordomain}` placeholder in voice-and-tone.md, triage-and-routing.md (do-not-auto-reply section), and person/project templates against the values above. Do not emit unresolved placeholders in `draft_body_text` or `draft_body_html`.
2. Use `my_company_domains` to decide "internal vs external" for audience classification (voice-and-tone.md "Audience classification heuristic" step 2).
3. Use `customer_domains` to assign the customer audience row before falling through to cold-outreach.
4. Use `my_email` to determine whether the user is in `To:`, `CC:`, or only on a thread — this matters for `rule_direct_question_to_me`, `rule_active_project_match`, and `rule_critical_project_cc_escalation` in triage-and-routing.md.

## Rules for editing

- Treat this file like a config file: values only, no prose, no auto-edits.
- The agent **never** proposes changes here. Memory proposals targeting `/Knowledge/00-Identity/_config.md` must be rejected by Power Automate's allow-list (see SETUP.md memory-proposal validation).
- If you add a new placeholder token to any knowledge file, add its binding here first.
