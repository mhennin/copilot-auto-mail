# Copilot Studio No-Admin Notes

Copilot Studio agent creation is tenant-policy dependent. In many organizations it requires access to an environment, licensing, and governance settings that a normal user cannot change.

If you can create an agent without admin help:

1. Create an agent named `Email Memory Steward`.
2. Paste `EmailMemorySteward.instructions.txt` into the agent instructions.
3. Add no actions that send, delete, or move email.
4. Use uploaded/reference files such as `EmailMemory.xlsx` and `MemoryBrief.txt` only if your tenant allows it.
5. Keep the agent review-only: it can classify, summarize, propose workbook rows, and draft text for review.
6. Test with one copied prompt packet before using it on real email batches.

If you cannot create an agent:

- Use Microsoft 365 Copilot Chat with `MemoryBrief.txt` and the prompts generated in `power-automate/copilot-prompts`.
- This is still the recommended no-admin baseline.
