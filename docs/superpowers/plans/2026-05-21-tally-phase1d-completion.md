# Tally Phase 1D — Phase 1 Completion

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Close the remaining **Phase 1 MVP** gaps from the [design spec](../specs/2026-05-06-tally-design.md) that are not covered by Phase 2/3 work. After 1D, Tally is a shippable personal alpha: complete hourly loop behaviors, full settings surface (including About), trustworthy privacy panel, context persistence, and documented distribution stubs.

**Architecture:** Builds on the existing `TallyCore` + `Apps/Tally` split. No new package targets unless a small `Update/` folder in the app. Reuse `ContextSnapshotRepository`, extend `Scheduler`/`CheckInOrchestrator`, add settings fields to `AppSettings` where needed.

**References:**
- [Design spec](../specs/2026-05-06-tally-design.md) §6.1–6.2, §7, §9 Phase 1
- [As-built](../2026-05-21-tally-as-built.md) — what already shipped
- Phase 1A / 1B / 1C plans (historical; do not re-execute)

**Prerequisite:** Phases 1A–1C and post-1C work (catch-up, partial Harvest, morning brief yesterday-only) as described in as-built.

---

## Scope decisions (read first)

| Item | 1D decision |
|------|-------------|
| Menubar missed-hour count badge | **Deferred (Task 16)** — catch-up summary card ships in 1D; badge on status item planned as follow-up |
| Morning brief composition (agenda / focus blocks) | **Out of scope** — Phase 3; keep yesterday-only brief |
| `ProjectRepository` / `projects` table | **Out of scope** — Phase 2 |
| Harvest mapping, auto-push, OAuth | **Out of scope** — Phase 2 |
| Full Sparkle appcast + hosted updates | **Out of scope** — stubs + `dist.sh` only (1C Task 6) |
| FM vs Claude eval scoring (live API) | **Optional Task 12** — fixtures already exist |

---

## Milestone M1 — Check-in flow (spec §6.1–6.2)

### Task 1: T−2 minute suggestion prefetch

**Problem:** `CheckInOrchestrator` runs the LLM at T0; slow models leave the user staring at “Thinking…” at the top of the hour.

**Approach:** Extend `Scheduler` (or add `PrefetchScheduler` in app) to fire a second callback **120 seconds before** each planned check-in instant. Prefetch stores results in a small in-memory cache keyed by `hourStart`.

**Files:**
- Modify: `Packages/TallyCore/Sources/Scheduler/Scheduler.swift` — optional `onPrefetch(at:)` callback, scheduled `nextFireTime - 120s`
- Create: `Apps/Tally/Sources/Tally/Orchestrator/SuggestionPrefetchCache.swift`
- Modify: `Apps/Tally/Sources/Tally/Orchestrator/CheckInOrchestrator.swift` — use cache at T0 if present; else run inline (current behavior)
- Modify: `Apps/Tally/Sources/Tally/AppDelegate.swift` — wire prefetch handler
- Tests: `Packages/TallyCore/Tests/SchedulerTests/SchedulerPrefetchTests.swift` (FixedClock: verify prefetch fires 120s before fire)

**Acceptance:**
- [ ] At T0, if prefetch succeeded, notch opens in `.ready` immediately (no loading spinner).
- [ ] If prefetch failed or was skipped (outside workday), T0 behavior unchanged.
- [ ] Settings change to workday/cadence invalidates cache for affected hours.

---

### Task 2: Idle hour detection (no LLM)

**Heuristic (pure function in TallyCore or app):** Hour is *idle* when, for `[hourStart, hourEnd)`:
- Zero calendar events overlapping, **and**
- Fewer than 2 distinct `frontApp` values in snapshots **or** all snapshots share the same app with no window title changes (if AX granted).

**Files:**
- Create: `Packages/TallyCore/Sources/TallyKit/IdleHourDetector.swift` (or `Apps/Tally/.../IdleHourDetector.swift` if app-only)
- Modify: `CheckInOrchestrator.performCheckIn` — branch before LLM
- Modify: `Apps/Tally/Sources/Tally/Notch/NotchCard.swift` — `.away` panel state: “Looks like you were away” + Skip / Log anyway
- Tests: `IdleHourDetectorTests.swift`

**Acceptance:**
- [ ] Idle hours never call `SuggestionEngine`.
- [ ] “Log anyway” opens free-text or minimal manual path and persists `.confirmed` or `.userTyped`.
- [ ] Non-idle hours unchanged.

---

### Task 3: Auto-dismiss → draft + click-outside → draft

**Current behavior:** `NotchPresenter` `onResignKey` / dismiss does **not** persist (see comment “without persisting anything”).

**Spec:** 30s untouched → top suggestion as `.draft`; click outside → top suggestion as `.draft`.

**Files:**
- Modify: `NotchPresenter.show` — pass `onDraft: (Suggestion?) -> Void` separate from `onClose`
- Modify: `NotchCard` — `Task.sleep(30s)` auto-dismiss when `.ready` and no interaction; cancel on any user action
- Modify: `CheckInOrchestrator` — `persistDraft(hourStart:, text:)` using top suggestion or empty description
- Tests: unit test draft persistence; manual verify timer

**Acceptance:**
- [ ] After 30s with suggestions visible, panel closes and DB has `.draft` with rank-1 text.
- [ ] Click-outside with suggestions → `.draft` (not silent dismiss).
- [ ] Escape still dismisses **without** draft (spec: Esc defers on failure path; align with “Quick log” empty state — document in code comment).
- [ ] Confirm / skip unchanged.

---

### Task 4: Accessibility degradation banner (one-time)

**Spec §6.2:** One-time banner when AX denied explaining window-title trade-off.

**Files:**
- Create: `Apps/Tally/Sources/Tally/State/AccessibilityBannerState.swift` (UserDefaults flag)
- Modify: `PermissionsStep` or first check-in after wizard — set flag when AX not trusted
- Modify: `MainSplitView` or `HistoryView` — thin banner with link to System Settings

**Acceptance:**
- [ ] Banner shows once until dismissed; never nags daily.

---

## Milestone M2 — Settings completion (spec §7)

### Task 5: About tab

**Files:**
- Create: `Apps/Tally/Sources/Tally/Windows/AboutTab.swift`
- Modify: `SettingsWindow.swift` — tab enum + `TabView` entry
- Create: `Apps/Tally/Sources/Tally/Data/DataAdministration.swift` — export all JSON/SQLite copy, delete all with confirmation alert

**UI (spec §7 About):**
- Version + build from `Bundle.main`
- “Check for updates” → calls Sparkle stub (Task 11) or disabled with “Not configured”
- “View on GitHub” → `NSWorkspace.shared.open` (URL constant in AboutTab)
- Reveal data folder in Finder (`~/Library/Application Support/Tally/`)
- Export all data / Delete all data (destructive confirm)

**Acceptance:**
- [ ] Fifth settings tab visible; all actions work on dev build.

---

### Task 6: General tab — menubar icon + launch at login

**Files:**
- Modify: `AppSettings.swift` — `showMenubarIcon: Bool`, `menubarIconStyle: enum { tally, clock, dot }`
- Modify: `GeneralTab.swift` — toggles + picker
- Modify: `MenubarController.swift` — respect show/hide; swap SF Symbol / template image per style
- Create: `Apps/Tally/Sources/Tally/System/LoginItemService.swift` — `SMAppService.mainApp.register()` / `unregister()` on toggle (macOS 13+)
- Modify: `AppDelegate` — apply login item when settings change

**Acceptance:**
- [ ] Hiding menubar icon removes `NSStatusItem`; app still runnable via reopen from Finder or future URL scheme (document: user must keep icon on or use Open at login).
- [ ] Launch at login toggle persists and survives relaunch.

---

### Task 7: Schedule tab — lunch, quiet windows, custom cadence

**Files:**
- Modify: `AppSettings.swift` — `quietWindows: [TimeRange]` (Codable, max ~5 rows in UI)
- Modify: `ScheduleTab.swift` — lunch start/end (reuse `TimeOfDayField`); quiet window list editor (add/remove row)
- Modify: `AppDelegate.makeWorkdayWindow` — pass `quietRanges`
- Modify: `makeCadence` — `.custom` uses `customIntervalMinutes: Int` (default 60); picker in Schedule

**Acceptance:**
- [ ] Lunch range suppresses scheduler fires (already in `WorkdayWindow`; now user-editable).
- [ ] Quiet ranges suppress fires (tests in `WorkdayWindowTests` extended).
- [ ] Custom cadence ≠ hourly when interval set to 30/45/90 etc.

**Note:** Morning brief composition toggles remain Phase 3 — only enable/disable + time stay in Schedule.

---

### Task 8: AI privacy panel — last real LLM payload

**Files:**
- Create: `Packages/TallyCore/Sources/SuggestionEngine/LastLLMCallStore.swift` — thread-safe holder of `LLMRequest` + raw response snippet (no secrets)
- Modify: `SuggestionEngine.suggest` — record last call after successful provider
- Modify: `AITab.swift` `PrivacyPanel` — read from store; show monospaced prompt + JSON payload
- Optional: `includeAttendeesInPrompt: Bool` in `AppSettings` + `PromptBuilder` gate (spec open question §10)

**Acceptance:**
- [ ] After one real check-in, privacy sheet shows the actual prompt body from that hour.
- [ ] Before any call, shows empty state (not fake example text).

---

## Milestone M3 — Context persistence (spec §5)

### Task 9: Wire observers → SQLite + daily prune

**Problem:** `context_snapshots` table exists; app only uses in-memory `ContextRingBuffer`.

**Approach:**
- On each snapshot written to ring buffer, also `insert` via `ContextSnapshotRepository` (batched: every 60s or every N snapshots to avoid write churn).
- `CheckInOrchestrator` / prefetch: read hour window from ring buffer first; optional fallback to `fetch(in:)` if ring buffer empty after relaunch.
- Daily maintenance: `Task` on app launch + every 24h: `pruneOlderThan(now - 7 days)`.

**Files:**
- Modify: `ActiveAppObserver` or `AppDelegate` — hold `ContextSnapshotRepository`, dual-write
- Create: `Apps/Tally/Sources/Tally/Orchestrator/ContextMaintenance.swift`
- Tests: integration test insert + fetch + prune (TallyStoreTests pattern)

**Acceptance:**
- [ ] After 1h of running, `sqlite3` shows rows in `context_snapshots`.
- [ ] Relaunch within 7 days can still build suggestions for recent hours from DB if ring buffer cold.
- [ ] Rows older than 7 days pruned.

---

## Milestone M4 — Distribution (1C Task 6)

### Task 10: `scripts/dist.sh`

**Files:**
- Create: `scripts/dist.sh`
- Modify: `README` or `docs/superpowers/2026-05-21-tally-as-built.md` — env var table

**Script behavior:**
1. Require `DEVELOPER_ID_APPLICATION`, `APPLE_ID`, `APP_SPECIFIC_PASSWORD`, `TEAM_ID` (or fail with instructions).
2. `swift build -c release` + `build-app.sh release` equivalent.
3. `codesign` with hardened runtime + entitlements.
4. `xcrun notarytool submit` + staple.
5. `hdiutil create` DMG.

**Acceptance:**
- [ ] Script exits 1 with clear message when env vars missing (CI-safe).
- [ ] Documented in script header; not run in automated tests.

---

### Task 11: Sparkle `Update/` stubs

**Files:**
- Create: `Apps/Tally/Sources/Tally/Update/UpdaterController.swift` — commented `SPUStandardUpdaterController` wiring
- Create: `Apps/Tally/Sources/Tally/Update/README.md` — appcast URL placeholder, EdDSA key generation steps
- Modify: `AboutTab` — “Check for updates” calls stub or shows “Configure Sparkle per Update/README”

**Acceptance:**
- [ ] Project builds without Sparkle SPM dependency (stubs only).
- [ ] About tab button does not crash.

---

## Milestone M5 — History & polish

### Task 12: History edit + refresh hook

**Files:**
- Modify: `HistoryView.swift` — tap row → sheet to edit description, toggle billable, change status draft→confirmed
- Modify: `TimeEntryRepository` — `update` already exists via `upsert`; use it
- Modify: `ManualEntryWindow` / `AppDelegate` — `onSaved` closure refreshes `HistoryViewModel`
- Modify: `MainSplitView` — pass refresh trigger or shared `@Observable` history store

**Acceptance:**
- [ ] Edit a draft entry from Today view; total hours recalculate.
- [ ] Manual entry appears without closing window.

---

### Task 13 (optional): Gated FM eval test

**Files:**
- Modify: `Packages/TallyCore/Tests/SuggestionEngineTests/EvalHarnessTests.swift`
- Add `@Test(.disabled("requires network and API keys"))` or env-gated `TALLY_LIVE_EVAL=1` test comparing FM vs Claude on `realistic-window.json`

**Acceptance:**
- [ ] Default `swift test` stays offline; live eval documented in test comment.

---

## Follow-up — Task 16: Menubar missed-hour badge (post-1D)

**Not part of 1D implementation.** User-requested enhancement: surface how many workday hours still need logging without opening the app.

**Behavior:**
- When `CatchupDetector` finds one or more missed hours (same rules as today’s lookback / lunch / quiet gating), set a visible count on the menubar status item — e.g. title suffix `3`, overlay text, or a small numeric badge beside the icon.
- Update the count when: app launches, wake-from-sleep, a check-in is confirmed/skipped/drafted, or catch-up queue is cleared.
- Clear the badge when there are zero missed hours.
- Tapping the menubar icon still opens the existing menu; optional: first menu row “Clear 3 pending check-ins…” that opens catch-up flow (can be a later polish).

**Files (likely):**
- `MenubarController.swift` — `setMissedCount(_:)` / `clearBadge()`
- `CatchupController.swift` — publish missed count after `detectAndPresent` / as queue drains
- `AppDelegate.swift` — wire count updates; respect `showMenubarIcon` (no badge when icon hidden)

**Acceptance:**
- [ ] With 2+ missed hours today, menubar shows `N` without opening Tally.
- [ ] After clearing hours (walk-through, skip, or auto-draft), badge clears.
- [ ] Badge does not fight catch-up summary card (both can coexist: badge = ambient signal, card = explicit action).

**Note:** Spec §6.2 originally described this for “more than 2 hours missed”; product can use the same detector count regardless of threshold.

---

## Milestone M6 — Verification & tag

### Task 14: Manual verification checklist

Automated (run 2026-05-27):

- [x] `./scripts/build-app.sh debug` — builds + signs with stable `Tally Dev` identity
- [x] `swift test` in TallyCore — 88 tests / 29 suites green
- [x] `swift test` in Tally app — 24 tests / 7 suites green

Manual UI (run before tagging):

- [ ] `./scripts/build-app.sh debug --open` launches without crash
- [ ] First-run wizard still completes
- [ ] Prefetch: at :58, CPU/network activity; at :00, instant suggestions
- [ ] Idle hour: simulate sparse snapshots → away UI
- [ ] 30s auto-dismiss creates draft in History
- [ ] About tab: reveal Finder, export/delete (test DB copy only)
- [ ] Launch at login toggle
- [ ] Lunch + quiet window suppress check-in
- [ ] Privacy panel after real check-in
- [ ] Integrations tab opens with **no repeating Keychain prompts** (post-fix verification)

### Task 15: Tag milestone

```bash
git tag phase1d-complete
```

Update [as-built](../2026-05-21-tally-as-built.md) changelog: Phase 1 MVP complete per 1D.

---

## File structure summary

```
Packages/TallyCore/Sources/
├── TallyKit/IdleHourDetector.swift          (Task 2)
├── Scheduler/Scheduler.swift                (Task 1 — prefetch callback)
└── SuggestionEngine/LastLLMCallStore.swift    (Task 8)

Apps/Tally/Sources/Tally/
├── Orchestrator/
│   ├── SuggestionPrefetchCache.swift        (Task 1)
│   ├── CheckInOrchestrator.swift              (Tasks 1–3)
│   └── ContextMaintenance.swift             (Task 9)
├── Notch/NotchPresenter.swift, NotchCard.swift (Tasks 3)
├── Windows/AboutTab.swift                     (Task 5)
├── System/LoginItemService.swift              (Task 6)
├── Data/DataAdministration.swift              (Task 5)
├── State/AccessibilityBannerState.swift       (Task 4)
└── Update/UpdaterController.swift, README.md  (Task 11)

scripts/dist.sh                                (Task 10)
```

---

## Suggested execution order

1. **M2 Task 8** (privacy store) — small, unblocks trust
2. **M1 Tasks 2–3** (idle + draft dismiss) — core UX
3. **M1 Task 1** (prefetch) — perf polish
4. **M2 Tasks 5–7** (settings)
5. **M3 Task 9** (context DB)
6. **M4 Tasks 10–11** (dist)
7. **M5 Task 12** (history)
8. **M1 Task 4** (banner) — can parallelize anytime
9. **M6** verify + tag

---

## Self-review

**Covers as-built “Phase 1 open” list:** prefetch, idle, auto-dismiss/draft, About, General menubar/login, Schedule lunch/quiet/custom cadence, privacy panel, context DB + prune, dist.sh, Sparkle stubs, history edit/refresh.

**Explicitly deferred:** menubar missed-hour badge (Task 16), morning brief blocks, ProjectRepository, Harvest Phase 2 features, full Sparkle shipping.

**Risk:** Prefetch + T0 race if user changes AI settings between T−2 and T0 — invalidate cache on settings change (called out in Task 1).

---

## Execution

Plan saved to `docs/superpowers/plans/2026-05-21-tally-phase1d-completion.md`.

**Next:** Subagent-driven (one task per session) or inline execution starting at Task 8 or Task 2 per suggested order above.
