# Tally — As-Built Reconciliation

- **Date:** 2026-05-21
- **Purpose:** Record what the repo actually contains today, and how it diverges from the [design spec](specs/2026-05-06-tally-design.md) and Phase 1 plans (1A / 1B / 1C). Use this before writing new plans so they match reality.
- **Status:** Living document — update when major features land or auth/integration choices change.

## How to use this doc

| Document | Role |
|----------|------|
| `specs/2026-05-06-tally-design.md` | Product intent (may be ahead of or behind code) |
| `plans/2026-05-06-tally-phase1{a,b,c}-*.md` | Step-by-step build recipes (mostly executed; some items superseded) |
| **This file** | Ground truth for implementation state and deliberate deltas |

When spec and as-built disagree, **treat as-built as implementation truth** until the spec is explicitly revised.

---

## Repository layout (actual)

```
billy-ng/
├── Packages/TallyCore/          # SwiftPM — shared libraries
│   ├── TallyKit/                # Domain types + Clock
│   ├── TallyStore/              # GRDB, migrations, repositories, KeychainStore
│   ├── ContextObservers/        # ActiveApp, Calendar, ring buffer, AX reader
│   ├── SuggestionEngine/        # LLM providers + PromptBuilder + engine
│   ├── Scheduler/               # WorkdayWindow, CheckInCadence, Scheduler, CatchupDetector
│   └── TallyTesting/            # Fixtures + MockLLMProvider
├── Apps/Tally/                  # SwiftPM executable — menubar app
│   └── Sources/Tally/
│       ├── Orchestrator/        # CheckInOrchestrator, CatchupController, MorningBriefRunner
│       ├── Notch/               # NotchPresenter, NotchCard, HUD pill, brief/catchup cards
│       ├── Integrations/        # HarvestClient, CSV export, export review UI (app-local, not ExportSinks/)
│       ├── Windows/             # Main, Settings tabs, ManualEntry
│       ├── History/, Wizard/, Menubar/, State/, Theme/
│       └── Resources/           # Info.plist, entitlements
├── scripts/build-app.sh         # Dev .app bundle (self-signed / ad-hoc)
└── docs/superpowers/            # Spec, plans, this file
```

**Not present (spec architecture, never created):**

- `ExportSinks/` package target (`TimeEntrySink`, `HarvestSink`, `CSVSink`)
- `NotchUI/` / `TallyUI/` separate targets (UI lives in app target)
- `Sources/Tally/Update/` Sparkle stubs (1C Task 6)
- `scripts/dist.sh` (notarize + DMG)
- `ProjectRepository` / `projects` table

---

## v1 release scope

**In:** every row in the matrix below marked Done. v1 ships as **open source**
(public repo + LICENSE): a signed + notarized DMG (Sparkle for self-update)
with **Harvest** as the only billing-platform integration. CSV export remains
as the no-credentials fallback. **All features are free** — no Pro tier, no
license keys, no payment processor.

**Out (post-v1):**
- Toggl + Clio sinks (community PRs welcome; same `TimeEntrySink` surface)
- Mac App Store distribution
- ~~Freemium / paid Pro~~ — cancelled 2026-07-31; see superseded [Phase 1F](plans/2026-05-28-tally-phase1f-pricing.md)

The `ExportSinks` package and `TimeEntrySink` protocol already exist (Phase 2),
so adding additional sinks post-release is a contained surface — they don't
block v1.

---

## Phase coverage matrix

| Area | Spec phase | Plan | As-built |
|------|------------|------|----------|
| TallyKit / TallyStore / observers / suggestion engine | 1 | 1A ✅ | Done — tag `phase1a-backend-complete` |
| Scheduler + workday gating | 1 | 1C ✅ | Done (`Scheduler` target) — tag `phase1c-scheduler-integration-complete` |
| Menubar app, settings (General/Schedule/AI), wizard, notch, history | 1 | 1B ✅ | Done — tag `phase1b-app-ui-complete` |
| Hourly check-in pipeline | 1 | 1C ✅ | Done (`CheckInOrchestrator` + `Scheduler`) |
| Wake catch-up | 1 (spec); deferred in 1C | 1D ✅ | Done (`CatchupController`, `CatchupDetector`, `CatchupSummaryCard`) |
| Prefetch, idle hour, auto-draft, About, login items, lunch/quiet, privacy panel, context DB, dist.sh, Sparkle stub, history edit | 1 | 1D ✅ | Done — tag `phase1d-complete` |
| Menubar missed-hour + sync-issue badges | 1/2 | 1D / 2 ✅ | Done (`MenubarController.setMissedHourCount` / `setSyncIssueCount`) |
| Morning brief (agenda / yesterday / focus blocks) | 3 | 3A ✅ | Done — `MorningBriefComposer` + `MorningBriefFocusPrompt`; tag `phase3a-morning-brief-complete` |
| Harvest export (sink protocol, mapping, auto-push, sync issues) | 2 | 2 ✅ | Done — tag `phase2-complete` |
| CSV export | 1 debug (`CSVSink`) | — | Done (app `CSVExporter`, not a package module) |
| Ollama / LM Studio providers | — | — | Done (not in original spec) |
| Signed DMG + Sparkle | 1 | 1C Task 6 / 1D ✅ | `build-app.sh` + `scripts/dist.sh`; Sparkle stub only |
| Toggl / Clio | 3 | — | **Post-v1** — deferred; v1 ships with Harvest as the only integration |
| Mac App Store | 3 | — | **Post-v1** — deferred; v1 ships as signed DMG + Sparkle |

---

## Implemented beyond original plans

### Catch-up (was “deferred” in 1C)

- `CatchupDetector` (Scheduler module) finds missed workday hours.
- `CatchupController` queues hours; summary card for multiple misses; walk-through vs auto-draft vs later.
- Policies: `ask` / `autoDraft` / `skip` in `AppSettings`.
- Lookback capped to **today only** (1 day) to avoid Monday pile-ups — narrower than spec’s “up to 2 hours / menubar chip for N”.

### Morning brief (spec Phase 3, started early)

- `MorningBriefRunner`: once per workday at `morningBriefAt`, gated by `morningBriefEnabled`.
- `MorningBriefCard`: yesterday total hours, entry counts, top entries — **not** composable blocks (agenda / focus).

### Harvest (spec Phase 2, started early)

- **Auth:** Personal Access Token + Account ID in Keychain — **not** OAuth2 as spec §6.5 / Phase 2 table describe.
- `HarvestClient`: push time entries, load project assignments.
- `IntegrationsTab`: PAT, defaults, project/task pickers.
- `HarvestExportReviewWindow`: per-entry project/task before push.
- Menubar: “Export Today to Harvest”.
- DB: `harvest_entry_id`, export timestamps, project/task IDs and display names on `time_entries` (migrations v3–v4).
- History: Harvest badge + project/task line when exported.

### Local LLM providers (not in spec)

- `OllamaProvider`, `LMStudioProvider` in SuggestionEngine.
- `AppSettings.Provider`: `.ollama`, `.lmStudio` with endpoint + model fields.
- `LocalModelPicker` in AI settings.
- `ProviderResolver` chains local provider → `FoundationModelsProvider` fallback.

### Other app features (not in Phase 1 plans)

- `ManualEntryWindow` — log an hour outside the scheduler.
- Check-in **loading state** on notch while LLM runs (important for slow local models).
- `playCheckInSound()` — tick / chime / off (General tab).
- Dev menubar debug items: sample check-in, real check-in, trigger brief.

---

## Deliberate or de-facto spec deltas

Track these when revising the design spec or writing Phase 2 plans.

| Topic | Design spec | As-built | Recommendation |
|-------|-------------|----------|----------------|
| Harvest auth | OAuth2 | PAT + Account ID | Decide: keep PAT for MVP and update spec, or plan OAuth migration |
| Export architecture | `ExportSinks` module + `TimeEntrySink` | App-local `HarvestClient` / `CSVExporter` | Phase 2 plan should either extract a module or document “app integrations layer” as permanent |
| LLM providers | Foundation / Claude / OpenAI / None | + Ollama, LM Studio | Add to spec §2 / §7 AI or mark as “community/local” |
| Catch-up UX | ≤2h auto sequence; menubar “Pending (N)” for more | Summary card + queue; today-only lookback; **badge planned** (Task 16 in [1D plan](plans/2026-05-21-tally-phase1d-completion.md#follow-up--task-16-menubar-missed-hour-badge-post-1d)) |
| Morning brief | Composable blocks in notch | Yesterday-only summary | Phase 3 plan extends current runner/cards |
| Check-in timing | Suggestions at T−2 min | Suggestions at fire (T0) | Phase 1D: prefetch vs accept on-demand |
| Context persistence | Ring buffer + SQLite `context_snapshots`, 7-day prune | Ring buffer in memory only; table exists, **not wired in app** | Phase 1D: wire observer → repo + daily prune |
| `projects` cache table | Per sink, refreshed on activation | Not implemented | Phase 2 with Harvest project list (today: live API fetch, no DB cache) |
| Distribution | `dist.sh` + Sparkle | `build-app.sh` dev bundle | Phase 1D / release plan |
| Codename | `billy-ng` repo | Product UI “Tally” | Unchanged |

---

## Phase 1 — spec items still open

Use these as the seed list for **Phase 1D (completion)** planning; not an implementation commitment here.

### Check-in flow (§6.1–6.2)

- [ ] T−2 minute suggestion prefetch
- [ ] Idle hour detection (“away” UI, no LLM)
- [ ] 30s auto-dismiss → top suggestion as `.draft`
- [ ] Click-outside → draft behavior (verify vs spec)
- [ ] ~~Menubar missed-hour badge~~ → **planned** as [Phase 1D Task 16](plans/2026-05-21-tally-phase1d-completion.md#follow-up--task-16-menubar-missed-hour-badge-post-1d) (post-1D; complements catch-up summary card)

### Settings (§7)

- [ ] **About** tab (version, updates, GitHub, data location, export/delete all)
- [ ] General: menubar icon visibility + icon style (B / clock / dot)
- [ ] General: **launch at login** wired (`SMAppService` / Login Items) — toggle exists, no-op
- [ ] Schedule: lunch break **UI** (values used in code; not editable in Schedule tab)
- [ ] Schedule: quiet windows **UI** (`WorkdayWindow.quietRanges` supported, always `[]` from settings)
- [ ] Schedule: morning brief **composition** toggles (agenda / yesterday / focus)
- [ ] AI: privacy panel shows **last real** prompt + payload (currently illustrative copy)
- [ ] Custom cadence meaning (`.custom` → same as hourly in `makeCadence`)

### Infrastructure

- [ ] `scripts/dist.sh` + notarization path (1C Task 6)
- [ ] Sparkle `Update/` stubs or real integration
- [ ] Persist context snapshots to DB + daily prune (`ContextSnapshotRepository` tested, unused in app)
- [ ] `ProjectRepository` / `projects` table (deferred from 1A)
- [ ] Notifications as check-in trigger (permission requested in wizard; not used to fire UI)
- [ ] Attendee privacy sub-toggle (spec open question §10)

### Polish

- [ ] History: edit draft/confirmed entries in UI
- [ ] History: refresh after manual entry (noted in `AppDelegate` comment)
- [ ] Foundation Models eval harness: fixtures exist; gated live FM vs Claude scoring optional (spec §10)

---

## Phase 2 — not started (plan TBD)

Spec items with **no** dedicated plan file yet:

- `TimeEntrySink` protocol + structured `HarvestSink`
- Project/task **mapping rules** engine
- Auto-push on confirm + retry/backoff
- Sync issues menubar badge
- Integrations: Connect/Disconnect, auto-push toggle, disabled Toggl/Clio cards
- OAuth vs PAT finalization

Existing code is a reasonable skeleton; Phase 2 plan should **refactor toward** or **formally abandon** the `ExportSinks` module split.

---

## Phase 3 — not started (plan TBD)

- Full composable morning brief (agenda, yesterday in numbers, LLM focus)
- `TogglSink`, `ClioSink`
- Mac App Store distribution prep

---

## Plan document status

| Plan | Execution state | Notes |
|------|-----------------|-------|
| `phase1a-backend.md` | Largely complete | Matches `Packages/TallyCore` except Scheduler moved to own target; no `ProjectRepository` |
| `phase1b-app-ui.md` | Largely complete | Settings lack About; Integrations tab added outside plan |
| `phase1c-scheduler-distribution.md` | Tasks 1–5 complete; Task 6 not done | Catch-up implemented though plan listed it “out of scope” |

**Suggested plan hygiene (optional follow-ups):**

1. Add one-line “See [as-built](2026-05-21-tally-as-built.md)” at top of spec + 1C plan.
2. Do **not** rewrite 1A–1C checklists in place — they are historical; new work goes in 1D / Phase 2 / Phase 3 plans.

---

## Test & build surface

- **Run app:** `./scripts/build-app.sh debug --open`
- **Tests:** `cd Packages/TallyCore && swift test`; `cd Apps/Tally && swift test`
- **Tags referenced in plans:** `phase1a-backend-complete`, `phase1b-app-ui-complete` — verify on branch before relying on them

---

## Next planning artifacts (ordered)

1. ~~As-built reconciliation~~ (this document)
2. ~~Phase 1D plan~~ — [Phase 1D plan](plans/2026-05-21-tally-phase1d-completion.md) ✅ tagged `phase1d-complete`
3. ~~Task 16 menubar badge~~ — shipped as part of 1D
4. ~~Phase 2 Harvest~~ — [Phase 2 plan](plans/2026-05-21-tally-phase2-harvest-export.md) ✅ tagged `phase2-complete`
5. ~~Phase 3A composable morning brief~~ — [Phase 3A plan](plans/2026-05-27-tally-phase3a-morning-brief.md) ✅ tagged `phase3a-morning-brief-complete`
6. **Phase 1E — close 1B/1D debt** ([plan](plans/2026-05-28-tally-phase1e-finish-1b1d.md)) — real Sparkle integration, app icon, About/menubar update wiring, first-run + empty-state polish, "How Tally works" intro, Settings tooltips, perf audit, manual UI checklist closeout. **Only gate left before v1.**
7. ~~Phase 1F — pricing~~ — [plan](plans/2026-05-28-tally-phase1f-pricing.md) **SUPERSEDED** (open source; no freemium)
8. **v1 release (open source)** ([plan](plans/2026-05-28-tally-v1-release.md)) — depends on **1E only**; LICENSE + public README, opt-in Sentry, privacy policy, `dist.sh` / `appcast/` / `release.sh`, cut + tag `v1.0.0`
9. _Post-v1:_ Toggl + Clio sinks (community / `TimeEntrySink`)
10. _Post-v1:_ Mac App Store distribution prep (optional)

---

## Changelog

| Date | Change |
|------|--------|
| 2026-05-21 | Initial as-built from spec/plans/code review |
| 2026-05-21 | Added link to Phase 1D completion plan |
| 2026-05-21 | Phase 1D implemented — see plan checkboxes |
| 2026-05-21 | Task 16: menubar missed-hour badge added to 1D plan as post-1D follow-up |
| 2026-05-21 | Phase 2 (Harvest export) implemented — `ExportSinks` module, `HarvestSink`, mapping rules, auto-push, sync-issue badge |
| 2026-05-25 | Fixed repeating Keychain prompts in Integrations tab (`isConnected` was calling `KeychainStore.get` on every SwiftUI body recompute; now reads cached `@State pat`) |
| 2026-05-27 | Phase 1D automated verification green (TallyCore 88/29, app 24/7, `build-app.sh` signs stably); awaiting manual UI checklist before `phase1d-complete` tag |
| 2026-05-27 | Tagged `phase1d-complete` and backfilled `phase2-complete` on commit `98340f8` |
| 2026-05-27 | Phase 3A plan written: composable morning brief (agenda / yesterday / focus blocks). Phase 3B (Toggl/Clio) and 3C (MAS) deferred |
| 2026-05-28 | Phase 3A implemented: `MorningBriefModel` / `MorningBriefBlock`, `morningBriefBlocks` setting + ScheduleTab toggles, `MorningBriefFocusPrompt`, `MorningBriefComposer`, runner rewired through composer, block-aware `MorningBriefCard`; TallyCore 98/31 + app 33/8 green; tag `phase3a-morning-brief-complete` |
| 2026-05-28 | **v1 scope decision:** Harvest is the only integration in v1. Toggl + Clio deferred to post-release (drop into existing `TimeEntrySink`). MAS also post-release. IntegrationsTab "Coming in Phase 3" heading retitled to "Coming after v1". Next planning artifact is a v1 release-readiness plan (Sparkle + notarization + polish) — not a Phase 3B plan |
| 2026-05-28 | First-cut v1 release-readiness plan written, then split (next row) after recognizing most of it was 1B/1D debt, not new work |
| 2026-05-28 | **Plan split:** Phase 1E = close 1B/1D foundational debt ([plan](plans/2026-05-28-tally-phase1e-finish-1b1d.md) — real Sparkle, app icon, About wiring, first-run polish, "How Tally works" intro, Settings tooltips, perf audit). v1 release ([plan](plans/2026-05-28-tally-v1-release.md)) = genuinely new release-time work (opt-in Sentry, privacy policy, public README + LICENSE, dist/appcast/release.sh, cut v1.0.0). 1E gates v1 |
| 2026-05-28 | **Pricing decision (later reversed):** freemium Pro tier planned in [Phase 1F](plans/2026-05-28-tally-phase1f-pricing.md). Never implemented. |
| 2026-07-31 | **Open source pivot:** Phase 1F superseded. No Pro tier / licenses / payment processor. v1 = public repo + LICENSE + free DMG + Sparkle. Only remaining gate is Phase 1E, then [v1 release](plans/2026-05-28-tally-v1-release.md). |
| 2026-07-31 | **LICENSE locked to MIT** — root `LICENSE` added (Copyright 2026 Justin Begley) |
| 2026-07-31 | Root `README.md` added (landing + build/test/roadmap; docs stay in-repo — GitHub Wiki explicitly rejected) |
