# No-Admin Power Automate Build Pack

Generated: 2026-05-17 13:24:29

This folder contains workflow specs and Power Automate Copilot prompts for the no-admin email triage POC.

Important constraint: Microsoft supports importing non-solution flow packages through the maker portal, but importing requires the destination user to configure connections, complete import setup, and have sufficient maker permissions in the destination environment. Microsoft Power Platform CLI solution import targets Dataverse solutions. This no-admin pack therefore generates build specs and Copilot prompts, not importable flow packages.

## Files

- `flow-specs/*.json`: machine-readable workflow specs.
- `copilot-prompts/*.txt`: prompts to paste into Power Automate Copilot.

## Recommended Order

1. Build `NA00 - Refresh Memory Brief (Manual)`.
2. Test NA00 against the uploaded workbook.
3. Build `NA00S - Refresh Memory Brief (Scheduled)` after NA00 works.
4. Build `NA01 - Queue Bootstrap Documents`.
5. Build `NA02 - Queue Email History Review`.
6. Build `NA10 - Incoming Email Triage` in dry-run mode.
7. Build `NA20 - Digest and Control Email`.
8. Build `NA11 - Safe Template Drafts` only after calibration.
9. Build `NA30 - Memory Proposal Review Helper` if helpful.

## How To Use A Prompt

From the repo root, for example `C:\work\auto-email-dbase`:

```powershell
pwsh -NoProfile -ExecutionPolicy Bypass -File .\scripts\Copy-FlowPrompt.ps1 -FlowId NA00 -OpenMaker
```

From the installed build pack root, for example `...\EmailCopilotPOC\PowerAutomateBuild`:

```powershell
pwsh -NoProfile -ExecutionPolicy Bypass -File .\scripts\Copy-FlowPrompt.ps1 -FlowId NA00 -OpenMaker
```

Then paste into Power Automate Copilot or use the prompt as your build checklist in the designer.

Valid flow IDs are `NA00`, `NA00S`, `NA01`, `NA02`, `NA10`, `NA11`, `NA20`, and `NA30`.

To copy the optional Copilot Studio instructions:

```powershell
pwsh -NoProfile -ExecutionPolicy Bypass -File .\scripts\Copy-CopilotStudioInstructions.ps1 -OpenCopilotStudio
```

## Required User Setup

- Upload `EmailMemory.xlsx` to `/EmailCopilotPOC/EmailMemory.xlsx` in OneDrive for Business.
- Create folders `/EmailCopilotPOC/BootstrapDocs`, `/EmailCopilotPOC/PromptPackets`, and `/EmailCopilotPOC/Exports`.
- Sign into the Office 365 Outlook, Excel Online (Business), and OneDrive for Business connectors as yourself.

## Safety Defaults

- `DryRun=true`
- `AllowFolderMoves=false`
- `AllowTemplateDrafts=false`

Keep those defaults until you have reviewed enough logged decisions.