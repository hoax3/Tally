# Stitch Reskin v1 Implementation Plan

> **For agentic workers:** Implement task-by-task. Spec: `docs/superpowers/specs/2026-08-01-tally-stitch-reskin-design.md`.

**Goal:** Reskin main window to Heavy Stitch shell (Colorhunt palette, no search): branded sidebar, Manual Entry CTA, greeting + week chart + card activity rows, 880×600 + frame autosave.

**Architecture:** Extend `HistoryViewModel` with Mon–Sun billable bars; restyle `MainSplitView` + `HistoryView`; wire Manual Entry callback through `MainWindow`/`AppDelegate`. Settings remain inlined sidebar pane.

**Tech Stack:** SwiftUI + AppKit hosting, existing `Palette`, GRDB via `TimeEntryRepository`.

---

### Task 1: Week chart aggregation (TDD)

**Files:** `HistoryViewModel.swift`, `HistoryViewModelTests.swift`

- [x] Expose `weekDayBars` (label, hours, isToday) for current week
- [x] Compute from week fetch on both `loadToday` and `loadThisWeek`
- [x] Tests for 7 bars + billable-only hours

### Task 2: History UI restyle

**Files:** `HistoryView.swift`, optional `WeeklySummaryChart.swift`

- [x] Greeting + total header
- [x] Weekly Summary chart
- [x] Card-style activity rows; keep edit sheet

### Task 3: Sidebar shell + Manual Entry

**Files:** `MainSplitView.swift`, `MainWindow.swift`, `AppDelegate.swift`

- [x] Brand, Manual Entry button, flat nav with symbols
- [x] Callback → `openManualEntry`

### Task 4: Window size + autosave

**Files:** `MainWindow.swift`

- [x] 880×600 default + `setFrameAutosaveName("TallyMainWindow")`

### Task 5: Verify

- [x] Build + unit tests
