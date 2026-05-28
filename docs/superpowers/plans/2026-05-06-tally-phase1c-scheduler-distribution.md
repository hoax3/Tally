# Tally Phase 1C — Scheduler, Integration & Distribution

**Goal:** Make Tally actually fire hourly check-ins. Wire the ContextObservers → SuggestionEngine → NotchPresenter → TallyStore pipeline. Document distribution path (Developer ID + DMG + Sparkle) without executing it (requires user's Apple Developer credentials).

**Architecture:** Add a `Scheduler` library target to `TallyCore` containing pure-logic `WorkdayWindow` (configurable workday gate) + service-style `Scheduler` (top-of-hour timer respecting the gate). In the app, a `CheckInOrchestrator` glues the four subsystems into one coherent flow per tick.

**Reference:** Phase 1A backend (`phase1a-backend-complete`), Phase 1B app shell (`phase1b-app-ui-complete`).

**As-built:** [2026-05-21-tally-as-built.md](../2026-05-21-tally-as-built.md) — catch-up and Harvest work landed after this plan was written; Task 6 (dist/Sparkle) is still open.

---

## File structure

```
Packages/TallyCore/Sources/Scheduler/
├── WorkdayWindow.swift        — pure value type, weekdays + start/end + lunch + quiet ranges
├── CheckInCadence.swift       — enum (every hour / every 30 min / custom interval)
└── Scheduler.swift            — runtime service with onFire callback

Packages/TallyCore/Tests/SchedulerTests/
├── WorkdayWindowTests.swift
└── SchedulerTests.swift

Apps/Tally/Sources/Tally/
├── Orchestrator/
│   └── CheckInOrchestrator.swift  — wires Scheduler + observers + engine + presenter + store

(modified: AppDelegate constructs and starts the orchestrator at launch)
```

---

## Tasks

### Task 1: `WorkdayWindow` value type + `CheckInCadence`

Pure value type in `Scheduler` module (TallyCore). Tests cover:
- `nextFireTime(after:cadence:)` returns the next top-of-hour within a working weekday/hour range
- weekday gating (skips non-workdays)
- lunch break gating (skips configured lunch range)
- quiet windows gating

Files:
- `WorkdayWindow.swift`, `CheckInCadence.swift`
- `WorkdayWindowTests.swift`

### Task 2: `Scheduler` runtime service

Service that schedules an async work loop firing `onFire(at:)` at each `WorkdayWindow.nextFireTime(...)`. Uses an injected `Clock`. Tests use `FixedClock` + a tight sleep override to verify the fire sequence without real time.

Files:
- `Scheduler.swift`
- `SchedulerTests.swift`

### Task 3: `CheckInOrchestrator`

App-level coordinator that holds references to:
- `ContextRingBuffer` (shared sink for both observers)
- `ActiveAppObserver`, `CalendarObserver` (started at launch)
- `SuggestionEngine` (rebuilt when settings change)
- `NotchPresenter`
- `TimeEntryRepository`

On each Scheduler tick:
1. Snapshot the ring buffer for the last hour
2. Pull overlapping calendar events
3. Call engine for suggestions
4. Present notch with `(hourLabel, suggestions, onConfirm, onSkip)`
5. Persist confirmed/skipped/draft entries to the repo

### Task 4: AppDelegate integration

In `applicationDidFinishLaunching`, after store + settings load:
- Build SchedulerConfig from `AppSettings`
- Build the LLM provider chain via `ProviderResolver`
- Construct `SuggestionEngine` with the chain
- Construct `ContextRingBuffer`, `ActiveAppObserver`, `CalendarObserver` and start them
- Construct `CheckInOrchestrator` and pass all dependencies
- Start the Scheduler

### Task 5: Live settings propagation

Listen to `SettingsStore.settings` changes:
- Workday/cadence changes → rebuild Scheduler config
- Provider changes → rebuild provider chain → reset SuggestionEngine

Use `Observation.withObservationTracking` or an explicit `@Observable` subscription.

### Task 6: Distribution stubs (documented, not executed)

Add `scripts/dist.sh` that produces a release build, signs with Developer ID (requires `$DEVELOPER_ID_APP` env var), notarizes via `xcrun notarytool`, and packages a DMG via `hdiutil`. The script fails early with clear instructions if Developer ID env vars are not set.

Sparkle integration: a `Sources/Tally/Update/` module with stubs that show where Sparkle's `SPUStandardUpdaterController` would plug in. Real Sparkle setup (private key generation, appcast XML hosting) is post-MVP — documented in a comment block but not implemented.

---

## Out of scope for 1C (deferred)

- Wake/sleep handling + catch-up policy — useful but not blocking the core hourly loop; can ship 1C without it and add as 1D.
- Mac App Store distribution prep
- Actual Sparkle integration (needs hosted appcast + signing key)
- Actual notarization (needs Apple Developer account)

These are all polish/distribution concerns. The core hourly loop ships in 1C as soon as Tasks 1–5 land.
