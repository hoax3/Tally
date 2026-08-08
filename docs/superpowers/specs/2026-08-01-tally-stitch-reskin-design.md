# Tally — Stitch Reskin v1 (Approach A)

- **Date:** 2026-08-01
- **Status:** Approved for implementation planning
- **Branch context:** Builds on combined Settings-in-main-window work
- **Source mock:** `stitch.html` (visual reference only; not a product IA source)

## 1. Summary

Reskin the main Tally window to match the Stitch mock’s **layout density** while keeping the existing **Colorhunt palette** and current information architecture (Today / This Week / Settings). No new product surfaces (search, projects, notifications, dashboard-as-separate-app).

## 2. Decisions

| Topic | Choice |
|---|---|
| Scope | Approach A — visual reskin of existing panes + Manual Entry CTA |
| Palette | Colorhunt / existing `Palette` tokens (not Stitch Material blue) |
| Layout density | Heavy Stitch shell **without search** |
| Week chart | Yes — Weekly Summary bars from real entry data |
| Custom fonts | No — keep SF / system + monospaced metadata |
| Glass / blur | Approximate with `Palette.panel` + hairline borders (no backdrop blur required) |
| Default window size | **880×600** |
| Window persistence | **Frame autosave** so reopen restores last size/position |

## 3. Information architecture

Sidebar (top → bottom):

1. **Tally** wordmark (accent color)
2. Primary button: **Manual Entry** → existing `AppDelegate.openManualEntry()`
3. Nav: **Today**, **This Week**, **Settings** (SF Symbols; selected = accent-tint background)
4. No Projects, Search, or notifications

Detail:

- **Today / This Week** → restyled `HistoryView` (greeting, totals, chart, card rows)
- **Settings** → existing inlined `SettingsRootView` tab strip (unchanged structure)

Menubar **Settings…** / ⌘, and catch-up AI deep-link continue to open the main window on Settings.

## 4. Visual design

### 4.1 Tokens

Keep [`Palette.swift`](../../../Apps/Tally/Sources/Tally/Theme/Palette.swift):

- `background` `#222831`
- `panel` `#31363F`
- `accent` `#76ABAE`
- `body` / `bodyDim` / `bodyFaint` / `hairline`

Apply consistently in sidebar, history cards, chart, and settings so the notch UI stays coherent (notch can keep current chrome; no palette fork).

### 4.2 Sidebar

- Brand headline in accent, semibold
- Manual Entry: filled accent button, full sidebar width
- Flat nav list (Stitch-style); section headers optional/faint if needed for Settings grouping — prefer flat Today / Week / Settings
- Real macOS traffic lights only (do **not** draw fake traffic lights)

### 4.3 History detail

**Header**

- Time-of-day greeting (`Good morning` / `Good afternoon` / `Good evening`)
- Vertical rule + label (`TODAY` or week equivalent) + billable total from `HistoryViewModel.billableTotalHours`

**Weekly Summary**

- Card containing 7 bars (Mon–Sun) for the current week
- Heights from **billable** hours per day (same basis as header totals), derived from loaded week data
- Highlight “today” bar with full accent; other days use accent at lower opacity
- Sparse/empty weeks: short/zero bars + quiet helper text — never invent sample data
- Shown on **Today** and **This Week** history panes; **hidden on Settings**

**Activity list**

- Entries as rounded `panel` cards with hairline border (not hairline-divided plain rows)
- Title = entry description; subtitle = time range (`HH:mm – HH:mm`)
- Trailing duration; keep edit affordance / sheet behavior
- Empty state copy remains helpful and on-brand

### 4.4 Settings detail

No greeting/chart chrome. Existing `TabView` tabs and grouped forms stay; only inherit any global background/type polish from the shell.

## 5. Window chrome

Update [`MainWindow.swift`](../../../Apps/Tally/Sources/Tally/Windows/MainWindow.swift):

- Initial content size **880×600** (was 720×480)
- Enable `NSWindow` frame autosave (e.g. name `TallyMainWindow`) so size/position persist across launches
- Keep transparent titlebar / fullSizeContentView behavior unless it fights the new sidebar brand row — prefer keeping current titlebar style

## 6. Wiring

| Piece | Change |
|---|---|
| `MainSplitView` | Brand, Manual Entry button, restyled nav; `onManualEntry` callback |
| `MainWindow` / `AppDelegate` | Pass manual-entry closure; window size + autosave |
| `HistoryView` / `HistoryViewModel` | Greeting header; per-day hours for chart; card rows |
| `SettingsRootView` | Minimal/no layout change |
| Menubar | Keep Log Manually; sidebar CTA is an additional entry point |

Chart data: extend `HistoryViewModel` (or a small helper) to expose `[weekday → hours]` for the loaded week without a second fetch when already on week mode; Today pane may load week aggregates for the chart only.

## 7. Non-goals (v1)

- Search field (functional or decorative)
- Projects navigation
- Notifications UI
- Stitch blue Material palette / Hanken Grotesk / Material Symbols
- Fake traffic lights
- Real glass `backdrop-filter` blur
- Separate Dashboard product surface beyond Today-as-landing

## 8. UX guardrails

1. Notch + menubar remain the capture path; main window is review + configure + manual entry.
2. One primary in-window action: Manual Entry.
3. Empty/sparse chart must not look broken.
4. Settings stays one click in the same window.
5. Do not add dead controls that imply unfinished features.

## 9. Verification

- Build app; open main window at ~880×600 (or restored autosave frame)
- Sidebar: brand, Manual Entry opens existing manual entry window, Today / Week / Settings navigate correctly
- Today: greeting, today total, week chart from real data, card rows, edit still works
- This Week: chart + grouped/card activity; billable footer still sensible
- Settings: tabs work; no chart/search
- Menubar Settings… and Manual Entry still work
- Existing unit tests (`HistoryViewModel`, settings) pass; add chart aggregation tests if new pure logic is extracted
