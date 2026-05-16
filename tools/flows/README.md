# tools/flows — Power Automate solution scaffolding

This folder contains the directory structure for packaging the four reusable auto-email
Power Automate flows as a Power Platform Solution (`pac solution`) so they can
be exported from one tenant and imported into another.

## Current state

The scaffolding is in place; **the flow JSON files themselves are not authored
out of the box**. Power Automate flow definitions are dense, tenant-specific
(connection references, agent GUIDs, environment-variable GUIDs), and very
sensitive to typos. Shipping unverified templates is worse than no templates —
they would silently import into a broken state.

Two supported workflows:

1. **First-time build (no templates yet)** — build Flow 0 through Flow 3 by hand
   following SETUP.md sections 9-12. Then run `.\tools\export-flows.ps1` to
   capture them into this folder. Commit the result to git.

2. **Rebuilding on a new tenant (templates present)** — `.\tools\setup.ps1`
   calls `import-flows.ps1`, which packs `AutoEmailSolution/`, creates a PAC
   deployment settings file from `tools/provision-state.json`, validates that
   connection references are bound, and imports the solution with those
   environment-variable values. Create the target tenant's Graph/SharePoint
   connections and five Copilot Studio agents before importing.

## Layout

```text
tools/flows/
├── README.md                          this file
├── AutoEmailSolution/
│   ├── Other/
│   │   ├── Solution.xml               solution manifest (created by pac on export)
│   │   └── Customizations.xml         (created by pac on export)
│   ├── Workflows/                     4 flow JSON files (after first export)
│   │   ├── AutoEmail-Flow0-Bootstrap.json
│   │   ├── AutoEmail-Flow1-IncomingTriage.json
│   │   ├── AutoEmail-Flow2-DailyControlEmail.json
│   │   └── AutoEmail-Flow3-NightlyMemoryLearning.json
│   └── EnvironmentVariableDefinitions/  one folder per env var
│       ├── ReadLaterFolderId/
│       ├── DraftsToFinishFolderId/
│       ├── NeedsMyJudgmentFolderId/
│       ├── DigestFolderId/
│       ├── AutoJunkFolderId/
│       ├── SharePointSiteUrl/
│       ├── SHADOW_MODE/
│       ├── MoveThreshold/
│       └── MyTimezone/
```

## Why not just ship pre-built flow JSON?

A working flow definition contains, per action:

- `metadata.operationMetadataId` GUIDs that must be unique per flow
- `parameters.$connections.value.{name}.connectionName` referencing a
  _connection reference_ that is tenant-specific
- Triggers and actions with `inputs.host.connectionName` and
  `inputs.host.apiId` that often shift across regions
- For Copilot Studio calls: the agent's `botId` which is a per-tenant GUID

Hand-authoring all of this and getting it to import cleanly takes hours of
trial and error per flow. Exporting from a known-good source is the supported
Microsoft path. SETUP.md sections 9-12 are the authoring guide; this folder is
how you preserve the result.

## Environment variables

The flows reference these (defined in `EnvironmentVariableDefinitions/`):

| Variable                  | Bound from                                | Notes                                                  |
| ------------------------- | ----------------------------------------- | ------------------------------------------------------ |
| `ReadLaterFolderId`       | `provision-state.json` outlook.folderIds  | Flow 1 routing target                                  |
| `DraftsToFinishFolderId`  | same                                      | Flow 1 routing target                                  |
| `NeedsMyJudgmentFolderId` | same                                      | Flow 1 routing target                                  |
| `DigestFolderId`          | same                                      | Flow 1 routing target                                  |
| `AutoJunkFolderId`        | same                                      | Flow 1 routing target                                  |
| `SharePointSiteUrl`       | `provision-state.json` sharepoint.siteUrl | All flows use this for list ops                        |
| `SHADOW_MODE`             | literal                                   | `true` for first week; flip after VALIDATION.md passes |
| `MoveThreshold`           | literal                                   | default 0.85                                           |
| `MyTimezone`              | `_config.md` my_timezone                  | Flow 2 + Flow 3 recurrence                             |
