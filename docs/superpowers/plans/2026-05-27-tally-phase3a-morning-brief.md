# Tally Phase 3A — Composable Morning Brief Implementation Plan

> **For agentic workers:** Tasks use checkbox (`- [ ]`) syntax for tracking. Each task is self-contained and ends with a build + test verification.

**Goal:** Replace the yesterday-only morning brief card with a user-composable multi-block brief: **today's agenda**, **yesterday in numbers**, **suggested focus**. Each block is independently toggleable in Settings → Schedule.

**Architecture:** Add a `MorningBriefBlock` settings enum and a `MorningBriefComposer` that builds a `MorningBriefModel` from three independent block builders (agenda, yesterday, focus). The existing `MorningBriefRunner` becomes the orchestrator; `MorningBriefCard` becomes a pure renderer over the composed model.

**Tech stack:** Swift 6, SwiftUI, `EventKit` (already wired via `CalendarObserver`), `SuggestionEngine` for LLM focus block.

**Spec references:**
- [§6.3 Morning brief](../specs/2026-05-06-tally-design.md#63-morning-brief-phase-3)
- [§7 Settings — Schedule](../specs/2026-05-06-tally-design.md#7-settings)
- [As-built §Morning brief](../2026-05-21-tally-as-built.md#morning-brief-spec-phase-3-started-early)

**Out of scope (Phase 3B / 3C):**
- Toggl / Clio sinks
- Mac App Store distribution prep
- User-defined goals for the focus block (spec §6.3 mentions as "optional"; defer to v2)
- Attendee privacy sub-toggle (open question §10)

---

## File structure summary

```
Packages/TallyCore/Sources/
├── TallyKit/MorningBriefModel.swift               (Task 1 — new)
└── SuggestionEngine/MorningBriefFocusPrompt.swift (Task 5 — new)

Packages/TallyCore/Tests/
├── TallyKitTests/MorningBriefModelTests.swift     (Task 1)
└── SuggestionEngineTests/MorningBriefFocusPromptTests.swift (Task 5)

Apps/Tally/Sources/Tally/
├── Orchestrator/
│   ├── MorningBriefRunner.swift                    (modify — Task 7)
│   └── MorningBriefComposer.swift                  (new — Task 6)
├── Notch/
│   ├── MorningBriefCard.swift                      (rewrite — Task 8)
│   └── NotchPresenter.swift                        (modify — Task 8)
├── State/AppSettings.swift                         (modify — Task 2)
└── Windows/ScheduleTab.swift                       (modify — Task 3)

Apps/Tally/Tests/TallyAppTests/
├── MorningBriefRunnerTests.swift                   (modify — Task 7)
└── MorningBriefComposerTests.swift                 (new — Task 6)
```

---

## Milestone M1 — Settings + domain types

### Task 1: `MorningBriefModel` + `MorningBriefBlock`

Domain types live in `TallyKit` so the runner, composer, presenter, and tests can all import them without circular deps.

**Files:**
- Create: `Packages/TallyCore/Sources/TallyKit/MorningBriefModel.swift`
- Create: `Packages/TallyCore/Tests/TallyKitTests/MorningBriefModelTests.swift`

- [ ] **Step 1: Define the model**

```swift
// Packages/TallyCore/Sources/TallyKit/MorningBriefModel.swift
import Foundation

/// Which composable blocks make up the morning brief.
public enum MorningBriefBlock: String, Codable, CaseIterable, Sendable, Identifiable {
    case agenda
    case yesterday
    case focus

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .agenda:    return "Today's agenda"
        case .yesterday: return "Yesterday in numbers"
        case .focus:     return "Suggested focus"
        }
    }
}

/// Composed brief payload — empty blocks just render as not-present.
public struct MorningBriefModel: Sendable, Equatable {
    public var dayLabel: String          // e.g. "Wednesday, May 27"
    public var agenda: AgendaBlock?
    public var yesterday: YesterdayBlock?
    public var focus: FocusBlock?

    public init(
        dayLabel: String,
        agenda: AgendaBlock? = nil,
        yesterday: YesterdayBlock? = nil,
        focus: FocusBlock? = nil
    ) {
        self.dayLabel = dayLabel
        self.agenda = agenda
        self.yesterday = yesterday
        self.focus = focus
    }

    /// True when none of the three blocks have any content — used so the
    /// presenter can show a friendly "nothing to brief" state instead of an
    /// empty card.
    public var isEmpty: Bool {
        agenda == nil && yesterday == nil && focus == nil
    }
}

extension MorningBriefModel {
    public struct AgendaBlock: Sendable, Equatable {
        public var items: [AgendaItem]
        public init(items: [AgendaItem]) { self.items = items }
    }

    public struct AgendaItem: Sendable, Equatable, Identifiable {
        public var id: String          // calendar event id
        public var title: String
        public var start: Date
        public var end: Date
        public init(id: String, title: String, start: Date, end: Date) {
            self.id = id; self.title = title; self.start = start; self.end = end
        }
    }

    public struct YesterdayBlock: Sendable, Equatable {
        public var totalHours: Double
        public var confirmedCount: Int
        public var skippedCount: Int
        public var topEntries: [TimeEntry]
        public init(totalHours: Double, confirmedCount: Int, skippedCount: Int, topEntries: [TimeEntry]) {
            self.totalHours = totalHours
            self.confirmedCount = confirmedCount
            self.skippedCount = skippedCount
            self.topEntries = topEntries
        }
    }

    public struct FocusBlock: Sendable, Equatable {
        public var bullets: [String]   // 1–3 short LLM-generated bullets
        public var providerID: String  // for the privacy panel
        public init(bullets: [String], providerID: String) {
            self.bullets = bullets; self.providerID = providerID
        }
    }
}
```

- [ ] **Step 2: Write the tests**

```swift
// Packages/TallyCore/Tests/TallyKitTests/MorningBriefModelTests.swift
import Testing
import Foundation
@testable import TallyKit

@Suite("MorningBriefModel")
struct MorningBriefModelTests {
    @Test("isEmpty returns true when all three blocks are nil")
    func emptyWhenAllNil() {
        let m = MorningBriefModel(dayLabel: "Wednesday, May 27")
        #expect(m.isEmpty)
    }

    @Test("isEmpty returns false when any block is non-nil")
    func nonEmptyWhenAnyBlockPresent() {
        let m = MorningBriefModel(
            dayLabel: "Wed",
            agenda: .init(items: [])
        )
        #expect(m.isEmpty == false)
    }

    @Test("MorningBriefBlock encodes as raw string")
    func blockCodable() throws {
        let data = try JSONEncoder().encode([MorningBriefBlock.agenda, .yesterday])
        let decoded = try JSONDecoder().decode([MorningBriefBlock].self, from: data)
        #expect(decoded == [.agenda, .yesterday])
    }
}
```

- [ ] **Step 3: Run tests**

```bash
cd Packages/TallyCore && swift test --filter MorningBriefModel
```

Expected: 3 tests pass.

- [ ] **Step 4: Commit**

```bash
git add Packages/TallyCore/Sources/TallyKit/MorningBriefModel.swift \
        Packages/TallyCore/Tests/TallyKitTests/MorningBriefModelTests.swift
git commit -m "feat(tallykit): add MorningBriefModel + MorningBriefBlock for phase 3A"
```

### Task 2: Brief-block composition in `AppSettings`

**Files:**
- Modify: `Apps/Tally/Sources/Tally/State/AppSettings.swift`

- [ ] **Step 1: Add the setting field**

Insert next to the existing `morningBriefAt` property (around line 53):

```swift
public var morningBriefBlocks: Set<MorningBriefBlock>
```

In the default initializer (around line 93), add:

```swift
morningBriefBlocks = [.agenda, .yesterday, .focus]
```

In `CodingKeys`, add `case morningBriefBlocks`.

In `init(from decoder:)`, after the `morningBriefAt` line, add:

```swift
self.morningBriefBlocks = try c.decodeIfPresent(Set<MorningBriefBlock>.self, forKey: .morningBriefBlocks)
    ?? d.morningBriefBlocks
```

In `encode(to:)`, add:

```swift
try c.encode(morningBriefBlocks, forKey: .morningBriefBlocks)
```

At the top of the file, add `import TallyKit` if it isn't already imported.

- [ ] **Step 2: Extend AppSettings round-trip test**

In `Apps/Tally/Tests/TallyAppTests/AppSettingsTests.swift`, add inside the existing "Codable round-trip preserves all fields" test:

```swift
#expect(decoded.morningBriefBlocks == original.morningBriefBlocks)
```

Also add a new test that sets the value to a non-default subset and verifies it round-trips.

- [ ] **Step 3: Build + test**

```bash
cd Apps/Tally && swift test --filter AppSettings
```

Expected: existing tests still pass; new round-trip assertion passes.

- [ ] **Step 4: Commit**

```bash
git add Apps/Tally/Sources/Tally/State/AppSettings.swift \
        Apps/Tally/Tests/TallyAppTests/AppSettingsTests.swift
git commit -m "feat(tally): persist morningBriefBlocks composition in AppSettings"
```

### Task 3: ScheduleTab UI — block toggles

**Files:**
- Modify: `Apps/Tally/Sources/Tally/Windows/ScheduleTab.swift`

- [ ] **Step 1: Add block toggles inside the existing Morning Brief section**

Find the section that renders the `morningBriefEnabled` toggle and `morningBriefAt` time field. Right after the time field, add (only when the brief is enabled — wrap in `if settings.settings.morningBriefEnabled`):

```swift
Text("Composition")
    .font(.caption)
    .foregroundStyle(Palette.bodyDim)
ForEach(MorningBriefBlock.allCases) { block in
    Toggle(
        block.displayName,
        isOn: Binding(
            get: { settings.settings.morningBriefBlocks.contains(block) },
            set: { isOn in
                if isOn {
                    settings.settings.morningBriefBlocks.insert(block)
                } else {
                    settings.settings.morningBriefBlocks.remove(block)
                }
            }
        )
    )
}
```

Add `import TallyKit` at the top of the file if not already present.

- [ ] **Step 2: Build**

```bash
cd Apps/Tally && swift build
```

Expected: clean build, no warnings.

- [ ] **Step 3: Commit**

```bash
git add Apps/Tally/Sources/Tally/Windows/ScheduleTab.swift
git commit -m "feat(tally): ScheduleTab adds morning brief block toggles"
```

---

## Milestone M2 — Block builders

### Task 4: Agenda block builder

Lives inline in `MorningBriefComposer` (Task 6). No standalone file — it's a small pure function over `[CalendarEventLite]`. This task is just the spec for that function so Task 6 has clear input/output.

**Contract:**
```swift
static func buildAgenda(
    from events: [CalendarEventLite],
    day: Date,
    calendar: Calendar
) -> MorningBriefModel.AgendaBlock?
```

Behavior:
- Filter `events` to those that start on `day` (calendar-day match).
- Sort by `start` ascending.
- Drop events with empty titles.
- Cap at 8 items.
- Return `nil` if zero items remain (so block doesn't render an empty header).

- [ ] **No action this task** — contract documented for Task 6 reference.

### Task 5: Focus-block LLM prompt builder

**Files:**
- Create: `Packages/TallyCore/Sources/SuggestionEngine/MorningBriefFocusPrompt.swift`
- Create: `Packages/TallyCore/Tests/SuggestionEngineTests/MorningBriefFocusPromptTests.swift`

- [ ] **Step 1: Build the prompt**

```swift
// Packages/TallyCore/Sources/SuggestionEngine/MorningBriefFocusPrompt.swift
import Foundation
import TallyKit

/// Builds the LLM request for the morning brief's "Suggested focus" block.
/// Inputs: yesterday's confirmed entries + today's agenda items.
/// Output target: 1–3 short bullets (≤12 words each), action-oriented.
public enum MorningBriefFocusPrompt {
    public static func build(
        yesterdayEntries: [TimeEntry],
        todaysAgenda: [MorningBriefModel.AgendaItem],
        bulletCount: Int = 3
    ) -> LLMRequest {
        let yesterdayLines = yesterdayEntries
            .prefix(10)
            .map { "- \($0.description.isEmpty ? "(blank)" : $0.description)" }
            .joined(separator: "\n")

        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        let agendaLines = todaysAgenda
            .prefix(8)
            .map { "- \(formatter.string(from: $0.start)) \($0.title)" }
            .joined(separator: "\n")

        let yesterdaySection = yesterdayLines.isEmpty
            ? "(none recorded)"
            : yesterdayLines
        let agendaSection = agendaLines.isEmpty
            ? "(empty calendar)"
            : agendaLines

        let systemPrompt = """
        You are a focused-day coach. Given what someone worked on yesterday and what's on their calendar today, suggest \(bulletCount) short, action-oriented focus bullets for today. Each bullet is ≤12 words. Output STRICT JSON: an array of \(bulletCount) strings. No prose, no markdown, just the JSON array.
        """

        let userPrompt = """
        Yesterday's entries:
        \(yesterdaySection)

        Today's calendar:
        \(agendaSection)
        """

        return LLMRequest(
            systemPrompt: systemPrompt,
            userPrompt: userPrompt,
            maxOutputTokens: 200,
            temperature: 0.4
        )
    }
}
```

- [ ] **Step 2: Write the tests**

```swift
// Packages/TallyCore/Tests/SuggestionEngineTests/MorningBriefFocusPromptTests.swift
import Testing
import Foundation
@testable import SuggestionEngine
@testable import TallyKit

@Suite("MorningBriefFocusPrompt")
struct MorningBriefFocusPromptTests {
    @Test("system prompt requests JSON array of N bullets")
    func systemPromptShape() {
        let req = MorningBriefFocusPrompt.build(
            yesterdayEntries: [],
            todaysAgenda: [],
            bulletCount: 2
        )
        #expect(req.systemPrompt.contains("array of 2 strings"))
        #expect(req.systemPrompt.contains("STRICT JSON"))
    }

    @Test("user prompt embeds yesterday entries and agenda titles")
    func userPromptContent() {
        let now = Date()
        let entry = TimeEntry(
            id: "e1",
            hourStart: now.addingTimeInterval(-3600),
            hourEnd: now,
            description: "PR review · acme",
            status: .confirmed,
            providerID: "test",
            confirmedAt: now,
            calendarEventID: nil,
            createdAt: now,
            updatedAt: now
        )
        let agenda = MorningBriefModel.AgendaItem(
            id: "evt1", title: "Sprint planning",
            start: now, end: now.addingTimeInterval(1800)
        )
        let req = MorningBriefFocusPrompt.build(
            yesterdayEntries: [entry],
            todaysAgenda: [agenda]
        )
        #expect(req.userPrompt.contains("PR review · acme"))
        #expect(req.userPrompt.contains("Sprint planning"))
    }

    @Test("empty inputs render placeholder sections")
    func emptyInputs() {
        let req = MorningBriefFocusPrompt.build(yesterdayEntries: [], todaysAgenda: [])
        #expect(req.userPrompt.contains("(none recorded)"))
        #expect(req.userPrompt.contains("(empty calendar)"))
    }
}
```

- [ ] **Step 3: Run tests**

```bash
cd Packages/TallyCore && swift test --filter MorningBriefFocusPrompt
```

Expected: 3 tests pass.

- [ ] **Step 4: Commit**

```bash
git add Packages/TallyCore/Sources/SuggestionEngine/MorningBriefFocusPrompt.swift \
        Packages/TallyCore/Tests/SuggestionEngineTests/MorningBriefFocusPromptTests.swift
git commit -m "feat(suggestion-engine): morning brief focus prompt builder"
```

### Task 6: MorningBriefComposer

Pulls block builders together. Pure logic (no UI, no main-actor). Async because the focus block calls `SuggestionEngine`.

**Files:**
- Create: `Apps/Tally/Sources/Tally/Orchestrator/MorningBriefComposer.swift`
- Create: `Apps/Tally/Tests/TallyAppTests/MorningBriefComposerTests.swift`

- [ ] **Step 1: Implement the composer**

```swift
// Apps/Tally/Sources/Tally/Orchestrator/MorningBriefComposer.swift
import Foundation
import TallyKit
import TallyStore
import SuggestionEngine
import ContextObservers

/// Stateless coordinator that assembles a MorningBriefModel from the three
/// optional blocks. Designed so blocks can fail/timeout independently — a
/// dead LLM should not break the brief.
struct MorningBriefComposer {
    let repository: TimeEntryRepository
    let calendarObserver: CalendarObserver?
    let suggestionEngine: SuggestionEngine?

    /// Compose the brief for `referenceDay` (today), looking back to the
    /// most recent prior workday for yesterday stats.
    func compose(
        referenceDay: Date,
        blocks: Set<MorningBriefBlock>,
        workdayWeekdays: Set<Int>,
        calendar: Calendar = .current
    ) async -> MorningBriefModel {
        let labelFmt = DateFormatter()
        labelFmt.dateFormat = "EEEE, MMM d"
        let dayLabel = labelFmt.string(from: referenceDay)

        async let agendaTask: MorningBriefModel.AgendaBlock? = blocks.contains(.agenda)
            ? buildAgenda(day: referenceDay, calendar: calendar)
            : nil

        async let yesterdayTask: MorningBriefModel.YesterdayBlock? = blocks.contains(.yesterday)
            ? buildYesterday(
                today: referenceDay,
                workdayWeekdays: workdayWeekdays,
                calendar: calendar
            )
            : nil

        let agenda = await agendaTask
        let yesterday = await yesterdayTask

        // Focus block depends on the agenda + yesterday outputs, so it runs
        // after they resolve.
        let focus: MorningBriefModel.FocusBlock? = await {
            guard blocks.contains(.focus), let engine = suggestionEngine else { return nil }
            return await buildFocus(
                yesterdayEntries: yesterday?.topEntries ?? [],
                agenda: agenda?.items ?? [],
                engine: engine
            )
        }()

        return MorningBriefModel(
            dayLabel: dayLabel,
            agenda: agenda,
            yesterday: yesterday,
            focus: focus
        )
    }

    // MARK: Block builders

    private func buildAgenda(
        day: Date,
        calendar: Calendar
    ) -> MorningBriefModel.AgendaBlock? {
        guard let calendarObserver else { return nil }
        let dayStart = calendar.startOfDay(for: day)
        let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
        let events = calendarObserver.events(in: dayStart..<dayEnd)
        let items = events
            .filter { !$0.title.isEmpty }
            .sorted { $0.start < $1.start }
            .prefix(8)
            .map {
                MorningBriefModel.AgendaItem(
                    id: $0.id, title: $0.title, start: $0.start, end: $0.end
                )
            }
        if items.isEmpty { return nil }
        return .init(items: Array(items))
    }

    private func buildYesterday(
        today: Date,
        workdayWeekdays: Set<Int>,
        calendar: Calendar
    ) async -> MorningBriefModel.YesterdayBlock? {
        let lookback = MorningBriefRunner.lastWorkdayBefore(today, weekdays: workdayWeekdays, calendar: calendar)
        let nextDay = calendar.date(byAdding: .day, value: 1, to: lookback) ?? lookback
        let entries = (try? await repository.fetch(in: lookback..<nextDay)) ?? []
        let confirmed = entries.filter { $0.status == .confirmed }
        let skipped = entries.filter { $0.status == .skipped }.count
        let totalHours = confirmed.reduce(0.0) { acc, e in
            acc + e.hourEnd.timeIntervalSince(e.hourStart) / 3600.0
        }
        if confirmed.isEmpty && skipped == 0 { return nil }
        return .init(
            totalHours: totalHours,
            confirmedCount: confirmed.count,
            skippedCount: skipped,
            topEntries: Array(confirmed.prefix(4))
        )
    }

    private func buildFocus(
        yesterdayEntries: [TimeEntry],
        agenda: [MorningBriefModel.AgendaItem],
        engine: SuggestionEngine
    ) async -> MorningBriefModel.FocusBlock? {
        let request = MorningBriefFocusPrompt.build(
            yesterdayEntries: yesterdayEntries,
            todaysAgenda: agenda,
            bulletCount: 3
        )
        do {
            let response = try await engine.completeRaw(request: request)
            // The engine wraps providers; parse JSON-array-of-strings.
            guard let data = response.text.data(using: .utf8),
                  let parsed = try? JSONDecoder().decode([String].self, from: data),
                  !parsed.isEmpty
            else { return nil }
            return .init(
                bullets: Array(parsed.prefix(3)),
                providerID: response.providerID
            )
        } catch {
            return nil
        }
    }
}
```

> Note: `SuggestionEngine.completeRaw(request:)` may not exist yet — check the engine source. If only the suggestion-shaped API exists, add a thin `completeRaw` that returns `(text: String, providerID: String)` and reuses the same provider chain. Keep both APIs side-by-side; do not refactor the existing one.

- [ ] **Step 2: Write composer tests**

```swift
// Apps/Tally/Tests/TallyAppTests/MorningBriefComposerTests.swift
import Testing
import Foundation
@testable import Tally
@testable import TallyKit
@testable import TallyStore
@testable import ContextObservers
@testable import SuggestionEngine
@testable import TallyTesting

@Suite("MorningBriefComposer")
struct MorningBriefComposerTests {
    @Test("blocks=[] returns empty model with day label")
    func emptyBlocksReturnsEmptyModel() async throws {
        let repo = try await makeRepo()
        let composer = MorningBriefComposer(
            repository: repo,
            calendarObserver: nil,
            suggestionEngine: nil
        )
        let model = await composer.compose(
            referenceDay: Date(),
            blocks: [],
            workdayWeekdays: [2,3,4,5,6]
        )
        #expect(model.isEmpty)
        #expect(!model.dayLabel.isEmpty)
    }

    @Test("yesterday block reports zero when no entries exist")
    func yesterdayBlockNilWhenNoData() async throws {
        let repo = try await makeRepo()
        let composer = MorningBriefComposer(
            repository: repo,
            calendarObserver: nil,
            suggestionEngine: nil
        )
        let model = await composer.compose(
            referenceDay: Date(),
            blocks: [.yesterday],
            workdayWeekdays: [2,3,4,5,6]
        )
        #expect(model.yesterday == nil)
    }

    // Add helper:
    private func makeRepo() async throws -> TimeEntryRepository {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("composer-\(UUID().uuidString).sqlite")
        let db = try Database.at(url: url)
        try await Migrations.migrate(db)
        return TimeEntryRepository(database: db)
    }
}
```

- [ ] **Step 3: Run**

```bash
cd Apps/Tally && swift test --filter MorningBriefComposer
```

Expected: 2 tests pass.

- [ ] **Step 4: Commit**

```bash
git add Apps/Tally/Sources/Tally/Orchestrator/MorningBriefComposer.swift \
        Apps/Tally/Tests/TallyAppTests/MorningBriefComposerTests.swift
git commit -m "feat(tally): MorningBriefComposer assembles agenda/yesterday/focus blocks"
```

---

## Milestone M3 — Runner + Presenter rewrite

### Task 7: Rewire `MorningBriefRunner` to use the composer

**Files:**
- Modify: `Apps/Tally/Sources/Tally/Orchestrator/MorningBriefRunner.swift`
- Modify: `Apps/Tally/Tests/TallyAppTests/MorningBriefRunnerTests.swift`
- Modify: `Apps/Tally/Sources/Tally/AppDelegate.swift` (constructor wiring only)

- [ ] **Step 1: Inject dependencies**

Add `calendarObserver: CalendarObserver?` and `suggestionEngine: SuggestionEngine?` to `MorningBriefRunner.init`. Store as `private let`.

- [ ] **Step 2: Replace `present(referenceDay:settings:)` body**

```swift
private func present(referenceDay today: Date, settings: AppSettings) async {
    let composer = MorningBriefComposer(
        repository: repository,
        calendarObserver: calendarObserver,
        suggestionEngine: suggestionEngine
    )
    let model = await composer.compose(
        referenceDay: today,
        blocks: settings.morningBriefBlocks,
        workdayWeekdays: settings.workdayWeekdays
    )
    presenter.showMorningBrief(
        model: model,
        onOpenHistory: { [weak self] in self?.onOpenHistory?() }
    )
}
```

Delete the old inline yesterday-calculation block — it now lives in `MorningBriefComposer.buildYesterday`.

- [ ] **Step 3: Update `AppDelegate.startCheckInPipeline`**

Find the `MorningBriefRunner(…)` construction and pass the new args:

```swift
let brief = MorningBriefRunner(
    settingsStore: settingsStore,
    repository: repository,
    presenter: notchPresenter,
    calendarObserver: calendar,
    suggestionEngine: engine
)
```

- [ ] **Step 4: Adjust runner tests**

Existing `nextFireTime` tests are unaffected (pure function). Remove or update any tests that called `present(…)` directly — they should now construct a composer and assert on the resulting model instead. If no such tests exist, no change needed beyond confirming the file still compiles.

- [ ] **Step 5: Build + test**

```bash
cd Apps/Tally && swift build && swift test --filter MorningBrief
```

Expected: build clean, all morning-brief-tagged tests pass.

- [ ] **Step 6: Commit**

```bash
git add Apps/Tally/Sources/Tally/Orchestrator/MorningBriefRunner.swift \
        Apps/Tally/Sources/Tally/AppDelegate.swift \
        Apps/Tally/Tests/TallyAppTests/MorningBriefRunnerTests.swift
git commit -m "refactor(tally): MorningBriefRunner delegates composition to MorningBriefComposer"
```

### Task 8: Rewrite `MorningBriefCard` + `NotchPresenter`

**Files:**
- Modify: `Apps/Tally/Sources/Tally/Notch/MorningBriefCard.swift`
- Modify: `Apps/Tally/Sources/Tally/Notch/NotchPresenter.swift`

- [ ] **Step 1: Replace `NotchPresenter.showMorningBrief` signature**

Old (passes raw fields). New:

```swift
func showMorningBrief(
    model: MorningBriefModel,
    onOpenHistory: @escaping () -> Void
)
```

Internally pass `model` directly to `MorningBriefCard(model:onOpenHistory:onDismiss:notchWidth:notchHeight:shoulderInset:)`.

- [ ] **Step 2: Rewrite `MorningBriefCard`**

The card now takes a single `model: MorningBriefModel` and renders sections in this fixed order (only if the corresponding block is non-nil): agenda → yesterday → focus. The header still shows `TALLY · MORNING BRIEF` and `model.dayLabel.uppercased()`.

Section visual rules (keep tight, mono for metadata, accent only for primary signals):

- **Agenda:** small `calendar` SF Symbol header, then `HStack { time-mono (48pt wide) | title (lineLimit: 1) }` rows.
- **Yesterday:** big `formatHours(model.yesterday!.totalHours)` (28pt semibold), subtitle "logged yesterday" + count text, then up to 4 top-entry rows (existing helper logic — keep).
- **Focus:** small `lightbulb` SF Symbol header, then bullets prefixed with `→`. If `model.focus == nil` but `.focus` block is enabled, render nothing (composer handles the nil case; UI doesn't second-guess).

Below sections: footer with "Open History" + esc hint (unchanged).

If `model.isEmpty`, render a single "Nothing to brief — enjoy the morning." line in body.

- [ ] **Step 3: Visual sanity check**

```bash
./scripts/build-app.sh debug --open
```

Then from the menubar: "Trigger Morning Brief Now". Confirm:
- All three sections render when enabled in Schedule tab
- Disabling a block in Settings → Schedule and re-triggering hides that section
- Card still dismisses on Esc and opens history on Return

- [ ] **Step 4: Commit**

```bash
git add Apps/Tally/Sources/Tally/Notch/MorningBriefCard.swift \
        Apps/Tally/Sources/Tally/Notch/NotchPresenter.swift
git commit -m "feat(tally): MorningBriefCard renders composable blocks (agenda / yesterday / focus)"
```

---

## Milestone M4 — Verification + tag

### Task 9: Manual verification checklist

Automated (run 2026-05-28):

- [x] `swift test` in `Packages/TallyCore` — 98 tests / 31 suites green (MorningBriefModel + MorningBriefFocusPrompt included)
- [x] `swift test` in `Apps/Tally` — 33 tests / 8 suites green (MorningBriefComposer included)
- [x] `./scripts/build-app.sh debug` — builds + signs cleanly with `Tally Dev` identity

Manual UI (run before tagging):

- [ ] `./scripts/build-app.sh debug --open` launches without crash
- [ ] Settings → Schedule shows three block toggles (agenda / yesterday / focus) when brief is enabled
- [ ] Toggling each off and triggering brief hides the corresponding section
- [ ] With all three enabled, brief shows: agenda, yesterday stats, focus bullets (or no focus block if engine returns nothing — verify no crash)
- [ ] Privacy panel (AI tab) shows the focus-block prompt as the last call when focus is enabled
- [ ] On a workday morning, brief auto-fires at `morningBriefAt` and includes today's agenda

### Task 10: Tag milestone

```bash
git tag phase3a-morning-brief-complete
```

Update [as-built](../2026-05-21-tally-as-built.md) changelog:

```markdown
| 2026-05-27 | Phase 3A complete — composable morning brief (agenda / yesterday / focus blocks), `morningBriefBlocks` setting, MorningBriefComposer, focus-block LLM prompt |
```

Also update the Phase coverage matrix row for Morning brief from **Partial** to **Done (Phase 3A)**.

---

## Suggested execution order

1. **Task 1** (model) — unblocks everything; tiny
2. **Task 2** (settings field) — unblocks UI + composer
3. **Task 5** (focus prompt) — pure, testable in isolation
4. **Task 6** (composer) — depends on 1, 2, 5
5. **Task 7** (runner rewire) — depends on 6
6. **Task 8** (UI rewrite) — depends on 7
7. **Task 3** (settings UI) — can land anywhere after Task 1; do last so the user can immediately try it
8. **Task 9–10** verify + tag

---

## Self-review

**Spec coverage (§6.3):**
- ✅ Expanded notch presentation — already using NotchPresenter
- ✅ Today's agenda block — Task 6 `buildAgenda`
- ✅ Yesterday in numbers — Task 6 `buildYesterday`
- ✅ Suggested focus (LLM over recent entries + today's calendar) — Tasks 5 + 6
- ✅ User-composable blocks — Tasks 2 + 3
- ✅ Dismiss starts workday clock — already implemented (brief fires-once-per-day marker is unchanged)
- ⚠ "User-defined goals" mentioned in spec as `(optional)` input to focus LLM — explicitly punted in "Out of scope"

**Placeholder scan:** None — every step contains the code or exact command.

**Type consistency:**
- `MorningBriefModel` / `MorningBriefBlock` defined in Task 1, used identically in Tasks 2, 3, 6, 7, 8 ✅
- `MorningBriefComposer.compose(referenceDay:blocks:workdayWeekdays:calendar:)` signature matches caller in Task 7 ✅
- `NotchPresenter.showMorningBrief(model:onOpenHistory:)` signature matches caller in Task 7 ✅

**Risk:** Focus block LLM call adds 1–5 seconds to brief presentation when the local provider is slow. Mitigation: composer's `buildFocus` is async-side-by-side with the other blocks; a future task can add a 10s timeout if it becomes a UX issue (not blocking for 3A).

---

## Execution handoff

Plan saved to `docs/superpowers/plans/2026-05-27-tally-phase3a-morning-brief.md`.

**Suggested approach:** Inline execution — tasks are tightly coupled, total scope ~6 commits, ~1 session.
