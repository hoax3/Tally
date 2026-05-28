# Tally Phase 2 — Harvest Export

**Goal:** Complete Harvest integration per spec §6.5 and §7 Integrations — mapping rules, auto-push, sync surfacing, and polished settings.

**Auth:** Personal Access Token (PAT) + Account ID — not OAuth2 (documented in as-built).

**Status:** Implemented 2026-05-21.

---

## Delivered

### ExportSinks module (`Packages/TallyCore`)

- `TimeEntrySink` protocol + `ExportContext` / `ExportResult`
- `HarvestMappingRule` + `HarvestMappingEngine` (app name → project/task)
- Tests: `ExportSinksTests/HarvestMappingEngineTests.swift`

### App integrations

- `HarvestSink` — `TimeEntrySink` adapter over `HarvestClient`
- `HarvestExportCoordinator` — auto-push queue, exponential backoff (up to 3 retries), sync-issue count
- `CheckInOrchestrator` — enqueues Harvest export on `.confirmed` when auto-push enabled

### Settings (`IntegrationsTab`)

- Connect / Disconnect (PAT in Keychain)
- Auto-push on confirm toggle
- Default project/task pickers
- Mapping rules list (add / delete)
- Toggl + Clio “Coming in Phase 3” placeholders

### Menubar badges

- Missed-hour count (Task 16 from 1D plan)
- Sync-issue count (`⚠N`) on Harvest export failures

### `AppSettings` fields

- `harvestAutoPushEnabled`
- `harvestMappingRules`
- `harvestDefaultProjectName` / `harvestDefaultTaskName`

---

## Manual test

1. Settings → Integrations → Connect Harvest (PAT + Account ID)
2. Load projects, set default project/task
3. Add rule: `Xcode` → client project
4. Enable auto-push; confirm a check-in → entry should export (check History Harvest badge)
5. Missed hours today → menubar shows count
6. Force bad project ID → menubar shows `⚠1`

---

## Deferred

- OAuth2 Harvest auth
- `ProjectRepository` / cached projects table
- History multi-select export (manual export today via menubar “Export Today”)
- Dedicated sync-issues panel in main window
