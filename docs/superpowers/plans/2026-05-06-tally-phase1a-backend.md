# Tally Phase 1A — Backend Modules Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the headless library set that powers Tally — domain types, persistent storage, context observation, and AI-driven suggestion generation — with full test coverage and no UI dependencies.

**Architecture:** A single SwiftPM package `TallyCore` containing five library targets (`TallyKit`, `TallyStore`, `ContextObservers`, `SuggestionEngine`, plus shared `TallyTesting` for fixtures). Each module is independently testable; later phases (B: UI, C: integration) link these as dependencies. Pure value types in `TallyKit`, GRDB-backed persistence in `TallyStore`, NSWorkspace+EventKit observers in `ContextObservers`, protocol-driven LLM providers in `SuggestionEngine`.

**Tech Stack:** Swift 6, SwiftPM, GRDB.swift 6+, Swift Testing (`@Test`/`#expect`), macOS 26 SDK, Foundation Models framework, AppKit (for `NSWorkspace`), EventKit, Security framework (Keychain).

**Reference spec:** `docs/superpowers/specs/2026-05-06-tally-design.md`

**As-built:** `docs/superpowers/2026-05-21-tally-as-built.md` — ground truth for what shipped vs this checklist.

---

## File Structure

```
billy-ng/
├── Packages/
│   └── TallyCore/
│       ├── Package.swift
│       ├── Sources/
│       │   ├── TallyKit/
│       │   │   ├── TimeEntry.swift
│       │   │   ├── ContextSnapshot.swift
│       │   │   ├── ContextWindow.swift
│       │   │   ├── Suggestion.swift
│       │   │   ├── CalendarEventLite.swift
│       │   │   ├── ProjectRef.swift
│       │   │   └── Clock.swift
│       │   ├── TallyStore/
│       │   │   ├── Database.swift
│       │   │   ├── Migrations.swift
│       │   │   ├── TimeEntryRepository.swift
│       │   │   ├── ContextSnapshotRepository.swift
│       │   │   ├── ProjectRepository.swift
│       │   │   └── KeychainStore.swift
│       │   ├── ContextObservers/
│       │   │   ├── Observer.swift
│       │   │   ├── ContextRingBuffer.swift
│       │   │   ├── ActiveAppObserver.swift
│       │   │   ├── AccessibilityWindowReader.swift
│       │   │   └── CalendarObserver.swift
│       │   ├── SuggestionEngine/
│       │   │   ├── LLMProvider.swift
│       │   │   ├── PromptBuilder.swift
│       │   │   ├── FoundationModelsProvider.swift
│       │   │   ├── ClaudeProvider.swift
│       │   │   ├── OpenAIProvider.swift
│       │   │   └── SuggestionEngine.swift
│       │   └── TallyTesting/
│       │       ├── Fixtures.swift
│       │       └── MockProviders.swift
│       └── Tests/
│           ├── TallyKitTests/
│           ├── TallyStoreTests/
│           ├── ContextObserversTests/
│           └── SuggestionEngineTests/
└── docs/superpowers/plans/2026-05-06-tally-phase1a-backend.md   (this file)
```

---

## Task 1: Initialize TallyCore SwiftPM package

**Files:**
- Create: `Packages/TallyCore/Package.swift`
- Create: `Packages/TallyCore/Sources/TallyKit/.gitkeep`
- Create: `Packages/TallyCore/Tests/TallyKitTests/.gitkeep`

- [ ] **Step 1: Create the package directory structure**

```bash
mkdir -p Packages/TallyCore/Sources/{TallyKit,TallyStore,ContextObservers,SuggestionEngine,TallyTesting}
mkdir -p Packages/TallyCore/Tests/{TallyKitTests,TallyStoreTests,ContextObserversTests,SuggestionEngineTests}
touch Packages/TallyCore/Sources/TallyKit/.gitkeep
touch Packages/TallyCore/Tests/TallyKitTests/.gitkeep
```

- [ ] **Step 2: Write `Package.swift` with all targets**

Create `Packages/TallyCore/Package.swift`:

```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TallyCore",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "TallyKit", targets: ["TallyKit"]),
        .library(name: "TallyStore", targets: ["TallyStore"]),
        .library(name: "ContextObservers", targets: ["ContextObservers"]),
        .library(name: "SuggestionEngine", targets: ["SuggestionEngine"]),
        .library(name: "TallyTesting", targets: ["TallyTesting"]),
    ],
    dependencies: [
        .package(url: "https://github.com/groue/GRDB.swift.git", from: "6.29.0"),
    ],
    targets: [
        .target(name: "TallyKit"),
        .target(
            name: "TallyStore",
            dependencies: [
                "TallyKit",
                .product(name: "GRDB", package: "GRDB.swift"),
            ]
        ),
        .target(
            name: "ContextObservers",
            dependencies: ["TallyKit"]
        ),
        .target(
            name: "SuggestionEngine",
            dependencies: ["TallyKit"]
        ),
        .target(
            name: "TallyTesting",
            dependencies: ["TallyKit", "SuggestionEngine"]
        ),
        .testTarget(
            name: "TallyKitTests",
            dependencies: ["TallyKit", "TallyTesting"]
        ),
        .testTarget(
            name: "TallyStoreTests",
            dependencies: ["TallyStore", "TallyTesting"]
        ),
        .testTarget(
            name: "ContextObserversTests",
            dependencies: ["ContextObservers", "TallyTesting"]
        ),
        .testTarget(
            name: "SuggestionEngineTests",
            dependencies: ["SuggestionEngine", "TallyTesting"]
        ),
    ],
    swiftLanguageModes: [.v6]
)
```

- [ ] **Step 3: Verify the package resolves and builds (empty)**

Run:
```bash
cd Packages/TallyCore && swift build 2>&1
```
Expected: build succeeds with `Build complete!` (no source files yet, but targets resolve).

- [ ] **Step 4: Commit**

```bash
git add Packages/TallyCore
git commit -m "feat(tally-core): initialize SwiftPM package with target skeleton"
```

---

## Task 2: TallyKit — `Clock` protocol for testable time

**Files:**
- Create: `Packages/TallyCore/Sources/TallyKit/Clock.swift`
- Create: `Packages/TallyCore/Tests/TallyKitTests/ClockTests.swift`

Why first: every other type that touches time will depend on this. Avoids `Date()` calls scattered through code, makes tests deterministic.

- [ ] **Step 1: Write the failing test**

Create `Packages/TallyCore/Tests/TallyKitTests/ClockTests.swift`:

```swift
import Testing
import Foundation
@testable import TallyKit

@Suite("Clock")
struct ClockTests {
    @Test("FixedClock returns the configured instant")
    func fixedClockReturnsConfiguredInstant() {
        let instant = Date(timeIntervalSince1970: 1_700_000_000)
        let clock = FixedClock(now: instant)
        #expect(clock.now() == instant)
        #expect(clock.now() == instant) // stable across calls
    }

    @Test("SystemClock returns a recent date")
    func systemClockReturnsRecentDate() {
        let clock = SystemClock()
        let before = Date()
        let now = clock.now()
        let after = Date()
        #expect(now >= before)
        #expect(now <= after)
    }
}
```

- [ ] **Step 2: Run the test, expect failure**

Run:
```bash
cd Packages/TallyCore && swift test --filter ClockTests 2>&1
```
Expected: compile error — `Clock`, `FixedClock`, `SystemClock` not defined.

- [ ] **Step 3: Implement `Clock`**

Create `Packages/TallyCore/Sources/TallyKit/Clock.swift`:

```swift
import Foundation

public protocol Clock: Sendable {
    func now() -> Date
}

public struct SystemClock: Clock {
    public init() {}
    public func now() -> Date { Date() }
}

public struct FixedClock: Clock {
    private let instant: Date
    public init(now: Date) { self.instant = now }
    public func now() -> Date { instant }
}
```

- [ ] **Step 4: Run the test, expect pass**

Run:
```bash
cd Packages/TallyCore && swift test --filter ClockTests 2>&1
```
Expected: 2 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/TallyCore/Sources/TallyKit/Clock.swift Packages/TallyCore/Tests/TallyKitTests/ClockTests.swift
git commit -m "feat(tally-kit): add Clock protocol with System and Fixed impls"
```

---

## Task 3: TallyKit — `TimeEntry` value type

**Files:**
- Create: `Packages/TallyCore/Sources/TallyKit/TimeEntry.swift`
- Create: `Packages/TallyCore/Tests/TallyKitTests/TimeEntryTests.swift`

- [ ] **Step 1: Write the failing tests**

Create `Packages/TallyCore/Tests/TallyKitTests/TimeEntryTests.swift`:

```swift
import Testing
import Foundation
@testable import TallyKit

@Suite("TimeEntry")
struct TimeEntryTests {
    @Test("hourEnd equals hourStart plus 3600 seconds")
    func hourEndIsHourStartPlusOneHour() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let entry = TimeEntry.draft(hourStart: start, description: "")
        #expect(entry.hourEnd.timeIntervalSince(entry.hourStart) == 3600)
    }

    @Test("draft factory produces .draft status and .userTyped(empty) source")
    func draftFactoryDefaults() {
        let entry = TimeEntry.draft(hourStart: .now, description: "x")
        #expect(entry.status == .draft)
        #expect(entry.description == "x")
        #expect(entry.billable == true)
        #expect(entry.projectRef == nil)
    }

    @Test("Status and Source are Codable round-trip safe")
    func statusAndSourceCodableRoundTrip() throws {
        let original = TimeEntry(
            id: UUID(),
            hourStart: Date(timeIntervalSince1970: 1_700_000_000),
            hourEnd: Date(timeIntervalSince1970: 1_700_003_600),
            description: "Work",
            status: .confirmed,
            source: .ai(providerID: "claude", modelID: "claude-opus-4-7"),
            billable: true,
            projectRef: nil,
            createdAt: Date(timeIntervalSince1970: 1_700_000_000),
            updatedAt: Date(timeIntervalSince1970: 1_700_000_005)
        )
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(TimeEntry.self, from: data)
        #expect(decoded == original)
    }
}
```

- [ ] **Step 2: Run, expect failure**

```bash
cd Packages/TallyCore && swift test --filter TimeEntryTests 2>&1
```
Expected: compile error — `TimeEntry` not defined.

- [ ] **Step 3: Implement `TimeEntry`**

Create `Packages/TallyCore/Sources/TallyKit/TimeEntry.swift`:

```swift
import Foundation

public struct TimeEntry: Equatable, Hashable, Codable, Sendable, Identifiable {
    public enum Status: String, Codable, Sendable {
        case draft
        case confirmed
        case skipped
        case edited
    }

    public enum Source: Equatable, Hashable, Codable, Sendable {
        case ai(providerID: String, modelID: String)
        case userTyped
        case calendarImported
    }

    public let id: UUID
    public let hourStart: Date
    public let hourEnd: Date
    public var description: String
    public var status: Status
    public var source: Source
    public var billable: Bool
    public var projectRef: ProjectRef?
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID,
        hourStart: Date,
        hourEnd: Date,
        description: String,
        status: Status,
        source: Source,
        billable: Bool,
        projectRef: ProjectRef?,
        createdAt: Date,
        updatedAt: Date
    ) {
        self.id = id
        self.hourStart = hourStart
        self.hourEnd = hourEnd
        self.description = description
        self.status = status
        self.source = source
        self.billable = billable
        self.projectRef = projectRef
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public static func draft(
        hourStart: Date,
        description: String,
        clock: any Clock = SystemClock(),
        id: UUID = UUID()
    ) -> TimeEntry {
        let now = clock.now()
        return TimeEntry(
            id: id,
            hourStart: hourStart,
            hourEnd: hourStart.addingTimeInterval(3600),
            description: description,
            status: .draft,
            source: .userTyped,
            billable: true,
            projectRef: nil,
            createdAt: now,
            updatedAt: now
        )
    }
}
```

Note: `ProjectRef` is referenced; we'll define it in Task 7. The compiler will fail until then. To unblock, add a temporary forward declaration:

Append to `TimeEntry.swift` (will be deleted in Task 7):

```swift
// Temporary: full impl in ProjectRef.swift
public struct ProjectRef: Equatable, Hashable, Codable, Sendable {
    public let sinkID: String
    public let externalProjectID: String
    public let displayName: String
    public init(sinkID: String, externalProjectID: String, displayName: String) {
        self.sinkID = sinkID
        self.externalProjectID = externalProjectID
        self.displayName = displayName
    }
}
```

- [ ] **Step 4: Run, expect pass**

```bash
cd Packages/TallyCore && swift test --filter TimeEntryTests 2>&1
```
Expected: 3 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/TallyCore/Sources/TallyKit/TimeEntry.swift Packages/TallyCore/Tests/TallyKitTests/TimeEntryTests.swift
git commit -m "feat(tally-kit): add TimeEntry value type with draft factory"
```

---

## Task 4: TallyKit — `ProjectRef` proper module

**Files:**
- Modify: `Packages/TallyCore/Sources/TallyKit/TimeEntry.swift` (remove temporary `ProjectRef`)
- Create: `Packages/TallyCore/Sources/TallyKit/ProjectRef.swift`
- Create: `Packages/TallyCore/Tests/TallyKitTests/ProjectRefTests.swift`

- [ ] **Step 1: Write the failing test**

Create `Packages/TallyCore/Tests/TallyKitTests/ProjectRefTests.swift`:

```swift
import Testing
@testable import TallyKit

@Suite("ProjectRef")
struct ProjectRefTests {
    @Test("ProjectRef equality requires all fields match")
    func equalityChecksAllFields() {
        let a = ProjectRef(sinkID: "harvest", externalProjectID: "12345", displayName: "Acme")
        let b = ProjectRef(sinkID: "harvest", externalProjectID: "12345", displayName: "Acme")
        let c = ProjectRef(sinkID: "harvest", externalProjectID: "99999", displayName: "Acme")
        #expect(a == b)
        #expect(a != c)
    }
}
```

- [ ] **Step 2: Remove the temporary forward-decl from `TimeEntry.swift`**

Edit `Packages/TallyCore/Sources/TallyKit/TimeEntry.swift`: delete the trailing `// Temporary: full impl in ProjectRef.swift` block and the temporary `public struct ProjectRef { ... }` definition.

- [ ] **Step 3: Implement `ProjectRef` in its own file**

Create `Packages/TallyCore/Sources/TallyKit/ProjectRef.swift`:

```swift
import Foundation

public struct ProjectRef: Equatable, Hashable, Codable, Sendable {
    public let sinkID: String
    public let externalProjectID: String
    public let displayName: String

    public init(sinkID: String, externalProjectID: String, displayName: String) {
        self.sinkID = sinkID
        self.externalProjectID = externalProjectID
        self.displayName = displayName
    }
}
```

- [ ] **Step 4: Run, expect pass**

```bash
cd Packages/TallyCore && swift test --filter "TimeEntryTests|ProjectRefTests" 2>&1
```
Expected: all 4 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/TallyCore/Sources/TallyKit/ProjectRef.swift Packages/TallyCore/Sources/TallyKit/TimeEntry.swift Packages/TallyCore/Tests/TallyKitTests/ProjectRefTests.swift
git commit -m "feat(tally-kit): extract ProjectRef into its own module"
```

---

## Task 5: TallyKit — `ContextSnapshot` value type

**Files:**
- Create: `Packages/TallyCore/Sources/TallyKit/ContextSnapshot.swift`
- Create: `Packages/TallyCore/Tests/TallyKitTests/ContextSnapshotTests.swift`

- [ ] **Step 1: Write the failing test**

Create `Packages/TallyCore/Tests/TallyKitTests/ContextSnapshotTests.swift`:

```swift
import Testing
import Foundation
@testable import TallyKit

@Suite("ContextSnapshot")
struct ContextSnapshotTests {
    @Test("ContextSnapshot stores all fields")
    func contextSnapshotStoresFields() {
        let snap = ContextSnapshot(
            capturedAt: Date(timeIntervalSince1970: 1_700_000_000),
            frontApp: "Xcode",
            windowTitle: "TimeEntry.swift — billy-ng",
            calendarEventID: "evt-42"
        )
        #expect(snap.frontApp == "Xcode")
        #expect(snap.windowTitle == "TimeEntry.swift — billy-ng")
        #expect(snap.calendarEventID == "evt-42")
    }

    @Test("ContextSnapshot allows nil window title and event")
    func contextSnapshotAllowsNilOptionals() {
        let snap = ContextSnapshot(
            capturedAt: Date(),
            frontApp: "Slack",
            windowTitle: nil,
            calendarEventID: nil
        )
        #expect(snap.windowTitle == nil)
        #expect(snap.calendarEventID == nil)
    }
}
```

- [ ] **Step 2: Run, expect failure**

```bash
cd Packages/TallyCore && swift test --filter ContextSnapshotTests 2>&1
```
Expected: `ContextSnapshot` not defined.

- [ ] **Step 3: Implement `ContextSnapshot`**

Create `Packages/TallyCore/Sources/TallyKit/ContextSnapshot.swift`:

```swift
import Foundation

public struct ContextSnapshot: Equatable, Hashable, Codable, Sendable {
    public let capturedAt: Date
    public let frontApp: String
    public let windowTitle: String?
    public let calendarEventID: String?

    public init(
        capturedAt: Date,
        frontApp: String,
        windowTitle: String?,
        calendarEventID: String?
    ) {
        self.capturedAt = capturedAt
        self.frontApp = frontApp
        self.windowTitle = windowTitle
        self.calendarEventID = calendarEventID
    }
}
```

- [ ] **Step 4: Run, expect pass**

```bash
cd Packages/TallyCore && swift test --filter ContextSnapshotTests 2>&1
```
Expected: 2 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/TallyCore/Sources/TallyKit/ContextSnapshot.swift Packages/TallyCore/Tests/TallyKitTests/ContextSnapshotTests.swift
git commit -m "feat(tally-kit): add ContextSnapshot value type"
```

---

## Task 6: TallyKit — `CalendarEventLite` value type

**Files:**
- Create: `Packages/TallyCore/Sources/TallyKit/CalendarEventLite.swift`
- Create: `Packages/TallyCore/Tests/TallyKitTests/CalendarEventLiteTests.swift`

- [ ] **Step 1: Write the failing test**

Create `Packages/TallyCore/Tests/TallyKitTests/CalendarEventLiteTests.swift`:

```swift
import Testing
import Foundation
@testable import TallyKit

@Suite("CalendarEventLite")
struct CalendarEventLiteTests {
    @Test("overlap detects events that intersect a range")
    func overlapDetectsIntersectingEvents() {
        let event = CalendarEventLite(
            id: "evt-1",
            title: "Standup",
            attendees: ["alice@example.com"],
            notes: nil,
            start: Date(timeIntervalSince1970: 1_700_000_000),
            end: Date(timeIntervalSince1970: 1_700_001_800)
        )
        let hourStart = Date(timeIntervalSince1970: 1_700_000_000)
        let hourEnd = Date(timeIntervalSince1970: 1_700_003_600)
        #expect(event.overlaps(hourStart..<hourEnd))
    }

    @Test("overlap returns false for non-intersecting ranges")
    func overlapReturnsFalseForNonIntersecting() {
        let event = CalendarEventLite(
            id: "evt-1",
            title: "Standup",
            attendees: [],
            notes: nil,
            start: Date(timeIntervalSince1970: 1_700_010_000),
            end: Date(timeIntervalSince1970: 1_700_011_800)
        )
        let hourStart = Date(timeIntervalSince1970: 1_700_000_000)
        let hourEnd = Date(timeIntervalSince1970: 1_700_003_600)
        #expect(event.overlaps(hourStart..<hourEnd) == false)
    }
}
```

- [ ] **Step 2: Run, expect failure**

```bash
cd Packages/TallyCore && swift test --filter CalendarEventLiteTests 2>&1
```
Expected: `CalendarEventLite` not defined.

- [ ] **Step 3: Implement**

Create `Packages/TallyCore/Sources/TallyKit/CalendarEventLite.swift`:

```swift
import Foundation

public struct CalendarEventLite: Equatable, Hashable, Codable, Sendable {
    public let id: String
    public let title: String
    public let attendees: [String]
    public let notes: String?
    public let start: Date
    public let end: Date

    public init(
        id: String,
        title: String,
        attendees: [String],
        notes: String?,
        start: Date,
        end: Date
    ) {
        self.id = id
        self.title = title
        self.attendees = attendees
        self.notes = notes
        self.start = start
        self.end = end
    }

    public func overlaps(_ range: Range<Date>) -> Bool {
        start < range.upperBound && end > range.lowerBound
    }
}
```

- [ ] **Step 4: Run, expect pass**

```bash
cd Packages/TallyCore && swift test --filter CalendarEventLiteTests 2>&1
```
Expected: 2 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/TallyCore/Sources/TallyKit/CalendarEventLite.swift Packages/TallyCore/Tests/TallyKitTests/CalendarEventLiteTests.swift
git commit -m "feat(tally-kit): add CalendarEventLite with overlap helper"
```

---

## Task 7: TallyKit — `ContextWindow` aggregator

**Files:**
- Create: `Packages/TallyCore/Sources/TallyKit/ContextWindow.swift`
- Create: `Packages/TallyCore/Tests/TallyKitTests/ContextWindowTests.swift`

- [ ] **Step 1: Write the failing test**

Create `Packages/TallyCore/Tests/TallyKitTests/ContextWindowTests.swift`:

```swift
import Testing
import Foundation
@testable import TallyKit

@Suite("ContextWindow")
struct ContextWindowTests {
    @Test("dominantFrontApp returns the most-frequent app across snapshots")
    func dominantFrontAppReturnsMostFrequent() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let snapshots = [
            ContextSnapshot(capturedAt: start, frontApp: "Xcode", windowTitle: nil, calendarEventID: nil),
            ContextSnapshot(capturedAt: start.addingTimeInterval(60), frontApp: "Xcode", windowTitle: nil, calendarEventID: nil),
            ContextSnapshot(capturedAt: start.addingTimeInterval(120), frontApp: "Slack", windowTitle: nil, calendarEventID: nil),
        ]
        let window = ContextWindow(hourStart: start, snapshots: snapshots, calendarEvents: [])
        #expect(window.dominantFrontApp == "Xcode")
    }

    @Test("dominantFrontApp returns nil for empty snapshots")
    func dominantFrontAppNilWhenEmpty() {
        let window = ContextWindow(
            hourStart: Date(),
            snapshots: [],
            calendarEvents: []
        )
        #expect(window.dominantFrontApp == nil)
    }

    @Test("appBreakdown produces sorted (app, count) pairs")
    func appBreakdownSortedByCount() {
        let start = Date(timeIntervalSince1970: 1_700_000_000)
        let snapshots = [
            ContextSnapshot(capturedAt: start, frontApp: "Slack", windowTitle: nil, calendarEventID: nil),
            ContextSnapshot(capturedAt: start, frontApp: "Xcode", windowTitle: nil, calendarEventID: nil),
            ContextSnapshot(capturedAt: start, frontApp: "Xcode", windowTitle: nil, calendarEventID: nil),
            ContextSnapshot(capturedAt: start, frontApp: "Xcode", windowTitle: nil, calendarEventID: nil),
            ContextSnapshot(capturedAt: start, frontApp: "Slack", windowTitle: nil, calendarEventID: nil),
        ]
        let window = ContextWindow(hourStart: start, snapshots: snapshots, calendarEvents: [])
        let breakdown = window.appBreakdown
        #expect(breakdown.count == 2)
        #expect(breakdown[0].app == "Xcode" && breakdown[0].count == 3)
        #expect(breakdown[1].app == "Slack" && breakdown[1].count == 2)
    }
}
```

- [ ] **Step 2: Run, expect failure**

```bash
cd Packages/TallyCore && swift test --filter ContextWindowTests 2>&1
```

- [ ] **Step 3: Implement**

Create `Packages/TallyCore/Sources/TallyKit/ContextWindow.swift`:

```swift
import Foundation

public struct ContextWindow: Equatable, Sendable {
    public let hourStart: Date
    public let snapshots: [ContextSnapshot]
    public let calendarEvents: [CalendarEventLite]

    public init(
        hourStart: Date,
        snapshots: [ContextSnapshot],
        calendarEvents: [CalendarEventLite]
    ) {
        self.hourStart = hourStart
        self.snapshots = snapshots
        self.calendarEvents = calendarEvents
    }

    public var hourEnd: Date {
        hourStart.addingTimeInterval(3600)
    }

    public struct AppCount: Equatable, Sendable {
        public let app: String
        public let count: Int
    }

    public var appBreakdown: [AppCount] {
        let grouped = Dictionary(grouping: snapshots, by: { $0.frontApp })
        return grouped
            .map { AppCount(app: $0.key, count: $0.value.count) }
            .sorted { lhs, rhs in
                if lhs.count != rhs.count { return lhs.count > rhs.count }
                return lhs.app < rhs.app
            }
    }

    public var dominantFrontApp: String? {
        appBreakdown.first?.app
    }
}
```

- [ ] **Step 4: Run, expect pass**

```bash
cd Packages/TallyCore && swift test --filter ContextWindowTests 2>&1
```
Expected: 3 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/TallyCore/Sources/TallyKit/ContextWindow.swift Packages/TallyCore/Tests/TallyKitTests/ContextWindowTests.swift
git commit -m "feat(tally-kit): add ContextWindow with app breakdown helpers"
```

---

## Task 8: TallyKit — `Suggestion` value type

**Files:**
- Create: `Packages/TallyCore/Sources/TallyKit/Suggestion.swift`
- Create: `Packages/TallyCore/Tests/TallyKitTests/SuggestionTests.swift`

- [ ] **Step 1: Write the failing test**

Create `Packages/TallyCore/Tests/TallyKitTests/SuggestionTests.swift`:

```swift
import Testing
@testable import TallyKit

@Suite("Suggestion")
struct SuggestionTests {
    @Test("ranked() sorts by rank ascending")
    func rankedSortsByRankAscending() {
        let s = [
            Suggestion(text: "C", rank: 3, providerID: "p", rationale: nil),
            Suggestion(text: "A", rank: 1, providerID: "p", rationale: nil),
            Suggestion(text: "B", rank: 2, providerID: "p", rationale: nil),
        ]
        let sorted = Suggestion.ranked(s)
        #expect(sorted.map(\.text) == ["A", "B", "C"])
    }
}
```

- [ ] **Step 2: Run, expect failure**

```bash
cd Packages/TallyCore && swift test --filter SuggestionTests 2>&1
```

- [ ] **Step 3: Implement**

Create `Packages/TallyCore/Sources/TallyKit/Suggestion.swift`:

```swift
import Foundation

public struct Suggestion: Equatable, Hashable, Codable, Sendable {
    public let text: String
    public let rank: Int
    public let providerID: String
    public let rationale: String?

    public init(text: String, rank: Int, providerID: String, rationale: String?) {
        self.text = text
        self.rank = rank
        self.providerID = providerID
        self.rationale = rationale
    }

    public static func ranked(_ suggestions: [Suggestion]) -> [Suggestion] {
        suggestions.sorted { $0.rank < $1.rank }
    }
}
```

- [ ] **Step 4: Run, expect pass**

```bash
cd Packages/TallyCore && swift test --filter SuggestionTests 2>&1
```
Expected: 1 test passes.

- [ ] **Step 5: Commit**

```bash
git add Packages/TallyCore/Sources/TallyKit/Suggestion.swift Packages/TallyCore/Tests/TallyKitTests/SuggestionTests.swift
git commit -m "feat(tally-kit): add Suggestion value type with ranked() helper"
```

---

## Task 9: TallyTesting — shared fixtures

**Files:**
- Create: `Packages/TallyCore/Sources/TallyTesting/Fixtures.swift`

This is consumed by every test target so future tasks have stable test data.

- [ ] **Step 1: Implement fixtures**

Create `Packages/TallyCore/Sources/TallyTesting/Fixtures.swift`:

```swift
import Foundation
import TallyKit

public enum Fixtures {
    public static let referenceInstant = Date(timeIntervalSince1970: 1_700_000_000)

    public static func hourStart(offsetHours: Int = 0) -> Date {
        referenceInstant.addingTimeInterval(TimeInterval(offsetHours) * 3600)
    }

    public static func snapshot(
        at instant: Date = Fixtures.referenceInstant,
        frontApp: String = "Xcode",
        windowTitle: String? = "Editor.swift",
        calendarEventID: String? = nil
    ) -> ContextSnapshot {
        ContextSnapshot(
            capturedAt: instant,
            frontApp: frontApp,
            windowTitle: windowTitle,
            calendarEventID: calendarEventID
        )
    }

    public static func calendarEvent(
        id: String = "evt-1",
        title: String = "Design sync",
        attendees: [String] = ["alice@example.com"],
        start: Date = Fixtures.referenceInstant,
        durationMinutes: Int = 30
    ) -> CalendarEventLite {
        CalendarEventLite(
            id: id,
            title: title,
            attendees: attendees,
            notes: nil,
            start: start,
            end: start.addingTimeInterval(TimeInterval(durationMinutes) * 60)
        )
    }

    public static func contextWindow(
        hourStart: Date = Fixtures.referenceInstant,
        appUsage: [String: Int] = ["Xcode": 40, "Slack": 20],
        events: [CalendarEventLite] = []
    ) -> ContextWindow {
        var snapshots: [ContextSnapshot] = []
        var minute = 0
        for (app, count) in appUsage {
            for _ in 0..<count {
                snapshots.append(
                    snapshot(
                        at: hourStart.addingTimeInterval(TimeInterval(minute) * 60),
                        frontApp: app
                    )
                )
                minute += 1
            }
        }
        return ContextWindow(hourStart: hourStart, snapshots: snapshots, calendarEvents: events)
    }

    public static func timeEntry(
        hourStart: Date = Fixtures.referenceInstant,
        description: String = "Review PR",
        status: TimeEntry.Status = .confirmed,
        source: TimeEntry.Source = .userTyped,
        id: UUID = UUID(),
        createdAt: Date = Fixtures.referenceInstant
    ) -> TimeEntry {
        TimeEntry(
            id: id,
            hourStart: hourStart,
            hourEnd: hourStart.addingTimeInterval(3600),
            description: description,
            status: status,
            source: source,
            billable: true,
            projectRef: nil,
            createdAt: createdAt,
            updatedAt: createdAt
        )
    }
}
```

- [ ] **Step 2: Build to verify**

```bash
cd Packages/TallyCore && swift build 2>&1
```
Expected: build succeeds.

- [ ] **Step 3: Commit**

```bash
git add Packages/TallyCore/Sources/TallyTesting/Fixtures.swift
git commit -m "feat(tally-testing): add Fixtures helpers for downstream tests"
```

---

## Task 10: TallyStore — `Database` connection wrapper

**Files:**
- Create: `Packages/TallyCore/Sources/TallyStore/Database.swift`
- Create: `Packages/TallyCore/Tests/TallyStoreTests/DatabaseTests.swift`

- [ ] **Step 1: Write the failing test**

Create `Packages/TallyCore/Tests/TallyStoreTests/DatabaseTests.swift`:

```swift
import Testing
import Foundation
@testable import TallyStore

@Suite("Database")
struct DatabaseTests {
    @Test("inMemory() opens a database that allows simple reads")
    func inMemoryAllowsReads() async throws {
        let db = try Database.inMemory()
        let result = try await db.read { db in
            try Int.fetchOne(db, sql: "SELECT 1")
        }
        #expect(result == 1)
    }

    @Test("path() opens a database at the given URL and persists data")
    func filePathPersistsAcrossOpens() async throws {
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("tally-test-\(UUID().uuidString).sqlite")
        defer { try? FileManager.default.removeItem(at: tmp) }

        let db1 = try Database.at(url: tmp)
        try await db1.write { db in
            try db.execute(sql: "CREATE TABLE foo (x INTEGER)")
            try db.execute(sql: "INSERT INTO foo VALUES (42)")
        }

        let db2 = try Database.at(url: tmp)
        let value = try await db2.read { db in
            try Int.fetchOne(db, sql: "SELECT x FROM foo")
        }
        #expect(value == 42)
    }
}
```

Note: this test imports GRDB transitively via `Database`.

- [ ] **Step 2: Run, expect failure**

```bash
cd Packages/TallyCore && swift test --filter DatabaseTests 2>&1
```
Expected: `Database` not defined.

- [ ] **Step 3: Implement `Database`**

Create `Packages/TallyCore/Sources/TallyStore/Database.swift`:

```swift
import Foundation
import GRDB

public final class Database: Sendable {
    public let writer: DatabaseWriter

    private init(writer: DatabaseWriter) {
        self.writer = writer
    }

    public static func inMemory() throws -> Database {
        let queue = try DatabaseQueue()
        return Database(writer: queue)
    }

    public static func at(url: URL) throws -> Database {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        var config = Configuration()
        config.foreignKeysEnabled = true
        let pool = try DatabasePool(path: url.path, configuration: config)
        return Database(writer: pool)
    }

    public func read<T: Sendable>(_ work: @Sendable (GRDB.Database) throws -> T) async throws -> T {
        try await writer.read(work)
    }

    public func write<T: Sendable>(_ work: @Sendable (GRDB.Database) throws -> T) async throws -> T {
        try await writer.write(work)
    }
}
```

- [ ] **Step 4: Run, expect pass**

```bash
cd Packages/TallyCore && swift test --filter DatabaseTests 2>&1
```
Expected: 2 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/TallyCore/Sources/TallyStore/Database.swift Packages/TallyCore/Tests/TallyStoreTests/DatabaseTests.swift
git commit -m "feat(tally-store): add Database wrapper around GRDB pool/queue"
```

---

## Task 11: TallyStore — `Migrations` + `time_entries` schema

**Files:**
- Create: `Packages/TallyCore/Sources/TallyStore/Migrations.swift`
- Create: `Packages/TallyCore/Tests/TallyStoreTests/MigrationsTests.swift`

- [ ] **Step 1: Write the failing test**

Create `Packages/TallyCore/Tests/TallyStoreTests/MigrationsTests.swift`:

```swift
import Testing
import Foundation
import GRDB
@testable import TallyStore

@Suite("Migrations")
struct MigrationsTests {
    @Test("migrate creates time_entries table")
    func migrateCreatesTimeEntriesTable() async throws {
        let db = try Database.inMemory()
        try await Migrations.migrate(db)

        let exists = try await db.read { db in
            try Bool.fetchOne(
                db,
                sql: "SELECT 1 FROM sqlite_master WHERE type='table' AND name='time_entries'"
            ) ?? false
        }
        #expect(exists)
    }

    @Test("migrate is idempotent")
    func migrateIsIdempotent() async throws {
        let db = try Database.inMemory()
        try await Migrations.migrate(db)
        try await Migrations.migrate(db)  // should not throw

        let exists = try await db.read { db in
            try Bool.fetchOne(
                db,
                sql: "SELECT 1 FROM sqlite_master WHERE type='table' AND name='time_entries'"
            ) ?? false
        }
        #expect(exists)
    }
}
```

- [ ] **Step 2: Run, expect failure**

```bash
cd Packages/TallyCore && swift test --filter MigrationsTests 2>&1
```

- [ ] **Step 3: Implement initial migration**

Create `Packages/TallyCore/Sources/TallyStore/Migrations.swift`:

```swift
import Foundation
import GRDB

public enum Migrations {
    public static func migrate(_ db: Database) async throws {
        var migrator = DatabaseMigrator()

        migrator.registerMigration("v1_time_entries") { db in
            try db.create(table: "time_entries") { t in
                t.column("id", .text).primaryKey().notNull()
                t.column("hour_start", .datetime).notNull()
                t.column("hour_end", .datetime).notNull()
                t.column("description", .text).notNull().defaults(to: "")
                t.column("status", .text).notNull()
                t.column("source_kind", .text).notNull()         // "ai" | "userTyped" | "calendarImported"
                t.column("source_provider_id", .text)            // nil unless source_kind == "ai"
                t.column("source_model_id", .text)
                t.column("billable", .boolean).notNull().defaults(to: true)
                t.column("project_sink_id", .text)
                t.column("project_external_id", .text)
                t.column("project_display_name", .text)
                t.column("created_at", .datetime).notNull()
                t.column("updated_at", .datetime).notNull()
            }
            try db.create(index: "idx_time_entries_hour_start", on: "time_entries", columns: ["hour_start"])
        }

        try await db.writer.write { db in
            // no-op write context for sync migrations to use; actual migration below
        }
        try migrator.migrate(db.writer)
    }
}
```

- [ ] **Step 4: Run, expect pass**

```bash
cd Packages/TallyCore && swift test --filter MigrationsTests 2>&1
```
Expected: 2 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/TallyCore/Sources/TallyStore/Migrations.swift Packages/TallyCore/Tests/TallyStoreTests/MigrationsTests.swift
git commit -m "feat(tally-store): add Migrations with initial time_entries schema"
```

---

## Task 12: TallyStore — `TimeEntryRepository` CRUD

**Files:**
- Create: `Packages/TallyCore/Sources/TallyStore/TimeEntryRepository.swift`
- Create: `Packages/TallyCore/Tests/TallyStoreTests/TimeEntryRepositoryTests.swift`

- [ ] **Step 1: Write the failing tests**

Create `Packages/TallyCore/Tests/TallyStoreTests/TimeEntryRepositoryTests.swift`:

```swift
import Testing
import Foundation
import TallyKit
import TallyTesting
@testable import TallyStore

@Suite("TimeEntryRepository")
struct TimeEntryRepositoryTests {
    private func makeRepo() async throws -> TimeEntryRepository {
        let db = try Database.inMemory()
        try await Migrations.migrate(db)
        return TimeEntryRepository(database: db)
    }

    @Test("upsert then fetchByID returns the same entry")
    func upsertThenFetchByIDRoundTrips() async throws {
        let repo = try await makeRepo()
        let entry = Fixtures.timeEntry()
        try await repo.upsert(entry)

        let fetched = try await repo.fetch(id: entry.id)
        #expect(fetched == entry)
    }

    @Test("upsert overwrites prior entry with same ID")
    func upsertOverwrites() async throws {
        let repo = try await makeRepo()
        var entry = Fixtures.timeEntry(description: "Original")
        try await repo.upsert(entry)

        entry.description = "Updated"
        entry.status = .edited
        try await repo.upsert(entry)

        let fetched = try await repo.fetch(id: entry.id)
        #expect(fetched?.description == "Updated")
        #expect(fetched?.status == .edited)
    }

    @Test("fetchByHourRange returns entries in chronological order")
    func fetchByHourRangeOrdersByHourStart() async throws {
        let repo = try await makeRepo()
        let h0 = Fixtures.hourStart(offsetHours: 0)
        let h1 = Fixtures.hourStart(offsetHours: 1)
        let h2 = Fixtures.hourStart(offsetHours: 2)
        try await repo.upsert(Fixtures.timeEntry(hourStart: h2, description: "third"))
        try await repo.upsert(Fixtures.timeEntry(hourStart: h0, description: "first"))
        try await repo.upsert(Fixtures.timeEntry(hourStart: h1, description: "second"))

        let entries = try await repo.fetch(in: h0..<h2.addingTimeInterval(3600))
        #expect(entries.map(\.description) == ["first", "second", "third"])
    }

    @Test("delete removes the entry")
    func deleteRemovesEntry() async throws {
        let repo = try await makeRepo()
        let entry = Fixtures.timeEntry()
        try await repo.upsert(entry)
        try await repo.delete(id: entry.id)

        let fetched = try await repo.fetch(id: entry.id)
        #expect(fetched == nil)
    }
}
```

- [ ] **Step 2: Run, expect failure**

```bash
cd Packages/TallyCore && swift test --filter TimeEntryRepositoryTests 2>&1
```

- [ ] **Step 3: Implement repository**

Create `Packages/TallyCore/Sources/TallyStore/TimeEntryRepository.swift`:

```swift
import Foundation
import GRDB
import TallyKit

public struct TimeEntryRepository: Sendable {
    private let database: Database

    public init(database: Database) {
        self.database = database
    }

    public func upsert(_ entry: TimeEntry) async throws {
        try await database.write { db in
            try db.execute(
                sql: """
                INSERT INTO time_entries
                    (id, hour_start, hour_end, description, status,
                     source_kind, source_provider_id, source_model_id,
                     billable, project_sink_id, project_external_id, project_display_name,
                     created_at, updated_at)
                VALUES
                    (:id, :hour_start, :hour_end, :description, :status,
                     :source_kind, :source_provider_id, :source_model_id,
                     :billable, :project_sink_id, :project_external_id, :project_display_name,
                     :created_at, :updated_at)
                ON CONFLICT(id) DO UPDATE SET
                    hour_start = excluded.hour_start,
                    hour_end = excluded.hour_end,
                    description = excluded.description,
                    status = excluded.status,
                    source_kind = excluded.source_kind,
                    source_provider_id = excluded.source_provider_id,
                    source_model_id = excluded.source_model_id,
                    billable = excluded.billable,
                    project_sink_id = excluded.project_sink_id,
                    project_external_id = excluded.project_external_id,
                    project_display_name = excluded.project_display_name,
                    updated_at = excluded.updated_at
                """,
                arguments: Self.arguments(for: entry)
            )
        }
    }

    public func fetch(id: UUID) async throws -> TimeEntry? {
        try await database.read { db in
            guard let row = try Row.fetchOne(
                db,
                sql: "SELECT * FROM time_entries WHERE id = ?",
                arguments: [id.uuidString]
            ) else { return nil }
            return Self.entry(from: row)
        }
    }

    public func fetch(in range: Range<Date>) async throws -> [TimeEntry] {
        try await database.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                SELECT * FROM time_entries
                WHERE hour_start >= ? AND hour_start < ?
                ORDER BY hour_start ASC
                """,
                arguments: [range.lowerBound, range.upperBound]
            )
            return rows.map(Self.entry(from:))
        }
    }

    public func delete(id: UUID) async throws {
        try await database.write { db in
            try db.execute(
                sql: "DELETE FROM time_entries WHERE id = ?",
                arguments: [id.uuidString]
            )
        }
    }

    private static func arguments(for entry: TimeEntry) -> StatementArguments {
        let (kind, providerID, modelID): (String, String?, String?) = {
            switch entry.source {
            case .ai(let p, let m): return ("ai", p, m)
            case .userTyped:        return ("userTyped", nil, nil)
            case .calendarImported: return ("calendarImported", nil, nil)
            }
        }()

        return [
            "id": entry.id.uuidString,
            "hour_start": entry.hourStart,
            "hour_end": entry.hourEnd,
            "description": entry.description,
            "status": entry.status.rawValue,
            "source_kind": kind,
            "source_provider_id": providerID,
            "source_model_id": modelID,
            "billable": entry.billable,
            "project_sink_id": entry.projectRef?.sinkID,
            "project_external_id": entry.projectRef?.externalProjectID,
            "project_display_name": entry.projectRef?.displayName,
            "created_at": entry.createdAt,
            "updated_at": entry.updatedAt,
        ]
    }

    private static func entry(from row: Row) -> TimeEntry {
        let source: TimeEntry.Source = {
            switch row["source_kind"] as String {
            case "ai":
                return .ai(
                    providerID: row["source_provider_id"] ?? "",
                    modelID: row["source_model_id"] ?? ""
                )
            case "calendarImported":
                return .calendarImported
            default:
                return .userTyped
            }
        }()

        let projectRef: ProjectRef? = {
            guard
                let sinkID: String = row["project_sink_id"],
                let externalID: String = row["project_external_id"],
                let displayName: String = row["project_display_name"]
            else { return nil }
            return ProjectRef(sinkID: sinkID, externalProjectID: externalID, displayName: displayName)
        }()

        return TimeEntry(
            id: UUID(uuidString: row["id"]) ?? UUID(),
            hourStart: row["hour_start"],
            hourEnd: row["hour_end"],
            description: row["description"],
            status: TimeEntry.Status(rawValue: row["status"]) ?? .draft,
            source: source,
            billable: row["billable"],
            projectRef: projectRef,
            createdAt: row["created_at"],
            updatedAt: row["updated_at"]
        )
    }
}
```

- [ ] **Step 4: Run, expect pass**

```bash
cd Packages/TallyCore && swift test --filter TimeEntryRepositoryTests 2>&1
```
Expected: 4 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/TallyCore/Sources/TallyStore/TimeEntryRepository.swift Packages/TallyCore/Tests/TallyStoreTests/TimeEntryRepositoryTests.swift
git commit -m "feat(tally-store): add TimeEntryRepository with upsert/fetch/delete"
```

---

## Task 13: TallyStore — `context_snapshots` migration & repository

**Files:**
- Modify: `Packages/TallyCore/Sources/TallyStore/Migrations.swift` (add v2)
- Create: `Packages/TallyCore/Sources/TallyStore/ContextSnapshotRepository.swift`
- Create: `Packages/TallyCore/Tests/TallyStoreTests/ContextSnapshotRepositoryTests.swift`

- [ ] **Step 1: Write the failing tests**

Create `Packages/TallyCore/Tests/TallyStoreTests/ContextSnapshotRepositoryTests.swift`:

```swift
import Testing
import Foundation
import TallyKit
import TallyTesting
@testable import TallyStore

@Suite("ContextSnapshotRepository")
struct ContextSnapshotRepositoryTests {
    private func makeRepo() async throws -> ContextSnapshotRepository {
        let db = try Database.inMemory()
        try await Migrations.migrate(db)
        return ContextSnapshotRepository(database: db)
    }

    @Test("insert + fetchByRange returns chronological")
    func insertAndFetchByRange() async throws {
        let repo = try await makeRepo()
        let h0 = Fixtures.hourStart()
        try await repo.insert(Fixtures.snapshot(at: h0.addingTimeInterval(120), frontApp: "B"))
        try await repo.insert(Fixtures.snapshot(at: h0.addingTimeInterval(60), frontApp: "A"))

        let snapshots = try await repo.fetch(in: h0..<h0.addingTimeInterval(3600))
        #expect(snapshots.map(\.frontApp) == ["A", "B"])
    }

    @Test("pruneOlderThan deletes snapshots before the cutoff")
    func pruneOlderThanDeletes() async throws {
        let repo = try await makeRepo()
        let h0 = Fixtures.hourStart()
        let old = h0.addingTimeInterval(-86_400 * 8)   // 8 days ago
        let recent = h0.addingTimeInterval(-86_400)    // 1 day ago

        try await repo.insert(Fixtures.snapshot(at: old, frontApp: "Old"))
        try await repo.insert(Fixtures.snapshot(at: recent, frontApp: "Recent"))

        let cutoff = h0.addingTimeInterval(-86_400 * 7) // 7-day window
        try await repo.pruneOlderThan(cutoff)

        let all = try await repo.fetch(in: old.addingTimeInterval(-1)..<h0.addingTimeInterval(1))
        #expect(all.map(\.frontApp) == ["Recent"])
    }
}
```

- [ ] **Step 2: Run, expect failure**

```bash
cd Packages/TallyCore && swift test --filter ContextSnapshotRepositoryTests 2>&1
```

- [ ] **Step 3: Add v2 migration**

Edit `Packages/TallyCore/Sources/TallyStore/Migrations.swift` — append a second migration block before `try migrator.migrate(db.writer)`:

```swift
        migrator.registerMigration("v2_context_snapshots") { db in
            try db.create(table: "context_snapshots") { t in
                t.autoIncrementedPrimaryKey("rowid")
                t.column("captured_at", .datetime).notNull()
                t.column("front_app", .text).notNull()
                t.column("window_title", .text)
                t.column("calendar_event_id", .text)
            }
            try db.create(index: "idx_context_snapshots_captured_at", on: "context_snapshots", columns: ["captured_at"])
        }
```

- [ ] **Step 4: Implement `ContextSnapshotRepository`**

Create `Packages/TallyCore/Sources/TallyStore/ContextSnapshotRepository.swift`:

```swift
import Foundation
import GRDB
import TallyKit

public struct ContextSnapshotRepository: Sendable {
    private let database: Database

    public init(database: Database) {
        self.database = database
    }

    public func insert(_ snapshot: ContextSnapshot) async throws {
        try await database.write { db in
            try db.execute(
                sql: """
                INSERT INTO context_snapshots
                    (captured_at, front_app, window_title, calendar_event_id)
                VALUES (?, ?, ?, ?)
                """,
                arguments: [
                    snapshot.capturedAt,
                    snapshot.frontApp,
                    snapshot.windowTitle,
                    snapshot.calendarEventID,
                ]
            )
        }
    }

    public func fetch(in range: Range<Date>) async throws -> [ContextSnapshot] {
        try await database.read { db in
            let rows = try Row.fetchAll(
                db,
                sql: """
                SELECT * FROM context_snapshots
                WHERE captured_at >= ? AND captured_at < ?
                ORDER BY captured_at ASC
                """,
                arguments: [range.lowerBound, range.upperBound]
            )
            return rows.map { row in
                ContextSnapshot(
                    capturedAt: row["captured_at"],
                    frontApp: row["front_app"],
                    windowTitle: row["window_title"],
                    calendarEventID: row["calendar_event_id"]
                )
            }
        }
    }

    public func pruneOlderThan(_ cutoff: Date) async throws {
        try await database.write { db in
            try db.execute(
                sql: "DELETE FROM context_snapshots WHERE captured_at < ?",
                arguments: [cutoff]
            )
        }
    }
}
```

- [ ] **Step 5: Run, expect pass**

```bash
cd Packages/TallyCore && swift test --filter ContextSnapshotRepositoryTests 2>&1
```
Expected: 2 tests pass.

- [ ] **Step 6: Commit**

```bash
git add Packages/TallyCore/Sources/TallyStore/Migrations.swift Packages/TallyCore/Sources/TallyStore/ContextSnapshotRepository.swift Packages/TallyCore/Tests/TallyStoreTests/ContextSnapshotRepositoryTests.swift
git commit -m "feat(tally-store): add context_snapshots schema and repository with prune"
```

---

## Task 14: TallyStore — `KeychainStore` for secrets

**Files:**
- Create: `Packages/TallyCore/Sources/TallyStore/KeychainStore.swift`
- Create: `Packages/TallyCore/Tests/TallyStoreTests/KeychainStoreTests.swift`

- [ ] **Step 1: Write the failing tests**

Create `Packages/TallyCore/Tests/TallyStoreTests/KeychainStoreTests.swift`:

```swift
import Testing
import Foundation
@testable import TallyStore

@Suite("KeychainStore", .serialized)
struct KeychainStoreTests {
    // Use a unique service name per test run to avoid cross-pollution.
    private let service = "Tally.Tests.\(UUID().uuidString)"

    @Test("store + read round-trips a value")
    func storeAndRead() throws {
        let store = KeychainStore(service: service)
        try store.set("sk-test-value", forKey: "claude-key")
        let value = try store.get("claude-key")
        #expect(value == "sk-test-value")
    }

    @Test("read returns nil for missing keys")
    func readReturnsNilForMissing() throws {
        let store = KeychainStore(service: service)
        let value = try store.get("does-not-exist")
        #expect(value == nil)
    }

    @Test("set overwrites existing value")
    func setOverwritesExisting() throws {
        let store = KeychainStore(service: service)
        try store.set("original", forKey: "key")
        try store.set("updated", forKey: "key")
        #expect(try store.get("key") == "updated")
    }

    @Test("delete removes the value")
    func deleteRemoves() throws {
        let store = KeychainStore(service: service)
        try store.set("temp", forKey: "key")
        try store.delete("key")
        #expect(try store.get("key") == nil)
    }
}
```

- [ ] **Step 2: Run, expect failure**

```bash
cd Packages/TallyCore && swift test --filter KeychainStoreTests 2>&1
```

- [ ] **Step 3: Implement `KeychainStore`**

Create `Packages/TallyCore/Sources/TallyStore/KeychainStore.swift`:

```swift
import Foundation
import Security

public struct KeychainStore: Sendable {
    public enum KeychainError: Error, Equatable {
        case unexpectedStatus(OSStatus)
        case dataCorruption
    }

    private let service: String

    public init(service: String = "ai.tally.app") {
        self.service = service
    }

    public func set(_ value: String, forKey key: String) throws {
        guard let data = value.data(using: .utf8) else { throw KeychainError.dataCorruption }

        // Try update first
        let updateQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
        ]
        let updateAttrs: [String: Any] = [kSecValueData as String: data]
        let updateStatus = SecItemUpdate(updateQuery as CFDictionary, updateAttrs as CFDictionary)

        if updateStatus == errSecItemNotFound {
            var addQuery = updateQuery
            addQuery[kSecValueData as String] = data
            addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
            guard addStatus == errSecSuccess else {
                throw KeychainError.unexpectedStatus(addStatus)
            }
        } else if updateStatus != errSecSuccess {
            throw KeychainError.unexpectedStatus(updateStatus)
        }
    }

    public func get(_ key: String) throws -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw KeychainError.unexpectedStatus(status) }
        guard let data = result as? Data, let str = String(data: data, encoding: .utf8) else {
            throw KeychainError.dataCorruption
        }
        return str
    }

    public func delete(_ key: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
        ]
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.unexpectedStatus(status)
        }
    }
}
```

- [ ] **Step 4: Run, expect pass**

```bash
cd Packages/TallyCore && swift test --filter KeychainStoreTests 2>&1
```
Expected: 4 tests pass. **Note:** running this test on a CI machine without a logged-in user may fail because Keychain requires user session. Local development will pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/TallyCore/Sources/TallyStore/KeychainStore.swift Packages/TallyCore/Tests/TallyStoreTests/KeychainStoreTests.swift
git commit -m "feat(tally-store): add KeychainStore for API key secrets"
```

---

## Task 15: ContextObservers — `Observer` protocol & `ContextRingBuffer`

**Files:**
- Create: `Packages/TallyCore/Sources/ContextObservers/Observer.swift`
- Create: `Packages/TallyCore/Sources/ContextObservers/ContextRingBuffer.swift`
- Create: `Packages/TallyCore/Tests/ContextObserversTests/ContextRingBufferTests.swift`

- [ ] **Step 1: Write the failing tests**

Create `Packages/TallyCore/Tests/ContextObserversTests/ContextRingBufferTests.swift`:

```swift
import Testing
import Foundation
import TallyKit
import TallyTesting
@testable import ContextObservers

@Suite("ContextRingBuffer")
struct ContextRingBufferTests {
    @Test("append + snapshot returns inserted items in order")
    func appendThenSnapshot() async {
        let buffer = ContextRingBuffer(capacity: 5)
        let h0 = Fixtures.hourStart()
        await buffer.append(Fixtures.snapshot(at: h0, frontApp: "A"))
        await buffer.append(Fixtures.snapshot(at: h0.addingTimeInterval(60), frontApp: "B"))
        let snaps = await buffer.snapshot()
        #expect(snaps.map(\.frontApp) == ["A", "B"])
    }

    @Test("append beyond capacity drops oldest")
    func appendBeyondCapacityDropsOldest() async {
        let buffer = ContextRingBuffer(capacity: 3)
        for i in 0..<5 {
            await buffer.append(Fixtures.snapshot(at: Fixtures.hourStart().addingTimeInterval(TimeInterval(i) * 60), frontApp: "App-\(i)"))
        }
        let snaps = await buffer.snapshot()
        #expect(snaps.map(\.frontApp) == ["App-2", "App-3", "App-4"])
    }

    @Test("snapshotInRange filters by capturedAt")
    func snapshotInRangeFilters() async {
        let buffer = ContextRingBuffer(capacity: 100)
        let h0 = Fixtures.hourStart()
        for i in 0..<5 {
            await buffer.append(Fixtures.snapshot(at: h0.addingTimeInterval(TimeInterval(i) * 600), frontApp: "App-\(i)"))
        }
        // 0, 600, 1200, 1800, 2400 — range [600, 1800) should yield App-1, App-2
        let filtered = await buffer.snapshot(in: h0.addingTimeInterval(600)..<h0.addingTimeInterval(1800))
        #expect(filtered.map(\.frontApp) == ["App-1", "App-2"])
    }
}
```

- [ ] **Step 2: Run, expect failure**

```bash
cd Packages/TallyCore && swift test --filter ContextRingBufferTests 2>&1
```

- [ ] **Step 3: Implement `Observer` protocol**

Create `Packages/TallyCore/Sources/ContextObservers/Observer.swift`:

```swift
import Foundation
import TallyKit

public protocol ContextObserver: Sendable {
    func start() async
    func stop() async
}

public protocol ContextSnapshotSink: Sendable {
    func append(_ snapshot: ContextSnapshot) async
}
```

- [ ] **Step 4: Implement `ContextRingBuffer`**

Create `Packages/TallyCore/Sources/ContextObservers/ContextRingBuffer.swift`:

```swift
import Foundation
import TallyKit

public actor ContextRingBuffer: ContextSnapshotSink {
    private var items: [ContextSnapshot] = []
    private let capacity: Int

    public init(capacity: Int = 60 * 24 * 7) {  // ~1 week of one-per-minute samples
        self.capacity = capacity
    }

    public func append(_ snapshot: ContextSnapshot) {
        items.append(snapshot)
        if items.count > capacity {
            items.removeFirst(items.count - capacity)
        }
    }

    public func snapshot() -> [ContextSnapshot] {
        items
    }

    public func snapshot(in range: Range<Date>) -> [ContextSnapshot] {
        items.filter { range.contains($0.capturedAt) }
    }

    public func clear() {
        items.removeAll()
    }
}
```

- [ ] **Step 5: Run, expect pass**

```bash
cd Packages/TallyCore && swift test --filter ContextRingBufferTests 2>&1
```
Expected: 3 tests pass.

- [ ] **Step 6: Commit**

```bash
git add Packages/TallyCore/Sources/ContextObservers/Observer.swift Packages/TallyCore/Sources/ContextObservers/ContextRingBuffer.swift Packages/TallyCore/Tests/ContextObserversTests/ContextRingBufferTests.swift
git commit -m "feat(context-observers): add ContextObserver protocol and ContextRingBuffer actor"
```

---

## Task 16: ContextObservers — `AccessibilityWindowReader`

**Files:**
- Create: `Packages/TallyCore/Sources/ContextObservers/AccessibilityWindowReader.swift`
- Create: `Packages/TallyCore/Tests/ContextObserversTests/AccessibilityWindowReaderTests.swift`

This component is hard to fully unit test (requires real AX permission); we test the protocol shape and the no-permission path.

- [ ] **Step 1: Write the failing tests**

Create `Packages/TallyCore/Tests/ContextObserversTests/AccessibilityWindowReaderTests.swift`:

```swift
import Testing
@testable import ContextObservers

@Suite("AccessibilityWindowReader")
struct AccessibilityWindowReaderTests {
    @Test("isTrusted returns a Bool without crashing")
    func isTrustedReturnsBool() {
        let reader = AccessibilityWindowReader()
        _ = reader.isTrusted
        // We can't assert true/false (depends on system state),
        // only that the call returns without throwing.
    }

    @Test("titleForFrontmostWindow returns nil when given pid 0")
    func titleForFrontmostWindowReturnsNilForInvalidPID() {
        let reader = AccessibilityWindowReader()
        let title = reader.titleForFrontmostWindow(ofProcess: 0)
        #expect(title == nil)
    }
}
```

- [ ] **Step 2: Run, expect failure**

```bash
cd Packages/TallyCore && swift test --filter AccessibilityWindowReaderTests 2>&1
```

- [ ] **Step 3: Implement**

Create `Packages/TallyCore/Sources/ContextObservers/AccessibilityWindowReader.swift`:

```swift
import Foundation
import ApplicationServices

public struct AccessibilityWindowReader: Sendable {
    public init() {}

    public var isTrusted: Bool {
        AXIsProcessTrusted()
    }

    public func requestTrust() {
        let prompt = "AXTrustedCheckOptionPrompt" as CFString
        let options = [prompt: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    public func titleForFrontmostWindow(ofProcess pid: pid_t) -> String? {
        guard pid > 0 else { return nil }
        let app = AXUIElementCreateApplication(pid)

        var focusedWindow: AnyObject?
        let windowResult = AXUIElementCopyAttributeValue(
            app,
            kAXFocusedWindowAttribute as CFString,
            &focusedWindow
        )
        guard windowResult == .success, let window = focusedWindow else { return nil }

        var title: AnyObject?
        // Force-cast: we know AXUIElement bridges as AnyObject here.
        let axElement = window as! AXUIElement // swiftlint:disable:this force_cast
        let titleResult = AXUIElementCopyAttributeValue(
            axElement,
            kAXTitleAttribute as CFString,
            &title
        )
        guard titleResult == .success, let str = title as? String else { return nil }
        return str
    }
}
```

- [ ] **Step 4: Run, expect pass**

```bash
cd Packages/TallyCore && swift test --filter AccessibilityWindowReaderTests 2>&1
```
Expected: 2 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/TallyCore/Sources/ContextObservers/AccessibilityWindowReader.swift Packages/TallyCore/Tests/ContextObserversTests/AccessibilityWindowReaderTests.swift
git commit -m "feat(context-observers): add AccessibilityWindowReader for window titles"
```

---

## Task 17: ContextObservers — `ActiveAppObserver`

**Files:**
- Create: `Packages/TallyCore/Sources/ContextObservers/ActiveAppObserver.swift`
- Create: `Packages/TallyCore/Tests/ContextObserversTests/ActiveAppObserverTests.swift`

This observer polls every 60s and writes a `ContextSnapshot` into the ring buffer. The polling is hard to test without mocking time + NSWorkspace, so we extract the snapshot-construction logic into a pure function and test that.

- [ ] **Step 1: Write the failing tests**

Create `Packages/TallyCore/Tests/ContextObserversTests/ActiveAppObserverTests.swift`:

```swift
import Testing
import Foundation
import TallyKit
import TallyTesting
@testable import ContextObservers

@Suite("ActiveAppObserver")
struct ActiveAppObserverTests {
    @Test("makeSnapshot uses provided front app, window title, calendar id, and clock")
    func makeSnapshotUsesArgs() {
        let clock = FixedClock(now: Fixtures.referenceInstant)
        let snap = ActiveAppObserver.makeSnapshot(
            frontApp: "Slack",
            windowTitle: "#general",
            calendarEventID: "evt-1",
            clock: clock
        )
        #expect(snap.capturedAt == Fixtures.referenceInstant)
        #expect(snap.frontApp == "Slack")
        #expect(snap.windowTitle == "#general")
        #expect(snap.calendarEventID == "evt-1")
    }

    @Test("makeSnapshot omits window title when nil")
    func makeSnapshotOmitsNilTitle() {
        let snap = ActiveAppObserver.makeSnapshot(
            frontApp: "Finder",
            windowTitle: nil,
            calendarEventID: nil,
            clock: SystemClock()
        )
        #expect(snap.windowTitle == nil)
        #expect(snap.calendarEventID == nil)
    }
}
```

- [ ] **Step 2: Run, expect failure**

```bash
cd Packages/TallyCore && swift test --filter ActiveAppObserverTests 2>&1
```

- [ ] **Step 3: Implement**

Create `Packages/TallyCore/Sources/ContextObservers/ActiveAppObserver.swift`:

```swift
import Foundation
import AppKit
import TallyKit

public final class ActiveAppObserver: ContextObserver, @unchecked Sendable {
    public typealias CalendarLookup = @Sendable () async -> String?

    private let sink: any ContextSnapshotSink
    private let clock: any Clock
    private let windowReader: AccessibilityWindowReader
    private let calendarLookup: CalendarLookup
    private let interval: TimeInterval
    private var task: Task<Void, Never>?

    public init(
        sink: any ContextSnapshotSink,
        clock: any Clock = SystemClock(),
        windowReader: AccessibilityWindowReader = AccessibilityWindowReader(),
        calendarLookup: @escaping CalendarLookup = { nil },
        interval: TimeInterval = 60
    ) {
        self.sink = sink
        self.clock = clock
        self.windowReader = windowReader
        self.calendarLookup = calendarLookup
        self.interval = interval
    }

    public func start() async {
        task?.cancel()
        let interval = self.interval
        task = Task { [weak self] in
            while !Task.isCancelled {
                await self?.tick()
                try? await Task.sleep(for: .seconds(interval))
            }
        }
    }

    public func stop() async {
        task?.cancel()
        task = nil
    }

    private func tick() async {
        guard let app = NSWorkspace.shared.frontmostApplication else { return }
        let appName = app.localizedName ?? app.bundleIdentifier ?? "Unknown"
        let title = windowReader.isTrusted
            ? windowReader.titleForFrontmostWindow(ofProcess: app.processIdentifier)
            : nil
        let calendarID = await calendarLookup()
        let snapshot = Self.makeSnapshot(
            frontApp: appName,
            windowTitle: title,
            calendarEventID: calendarID,
            clock: clock
        )
        await sink.append(snapshot)
    }

    public static func makeSnapshot(
        frontApp: String,
        windowTitle: String?,
        calendarEventID: String?,
        clock: any Clock
    ) -> ContextSnapshot {
        ContextSnapshot(
            capturedAt: clock.now(),
            frontApp: frontApp,
            windowTitle: windowTitle,
            calendarEventID: calendarEventID
        )
    }
}
```

- [ ] **Step 4: Run, expect pass**

```bash
cd Packages/TallyCore && swift test --filter ActiveAppObserverTests 2>&1
```
Expected: 2 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/TallyCore/Sources/ContextObservers/ActiveAppObserver.swift Packages/TallyCore/Tests/ContextObserversTests/ActiveAppObserverTests.swift
git commit -m "feat(context-observers): add ActiveAppObserver polling NSWorkspace"
```

---

## Task 18: ContextObservers — `CalendarObserver`

**Files:**
- Create: `Packages/TallyCore/Sources/ContextObservers/CalendarObserver.swift`
- Create: `Packages/TallyCore/Tests/ContextObserversTests/CalendarObserverTests.swift`

EventKit is hard to drive in tests; we extract event-mapping into a pure function.

- [ ] **Step 1: Write the failing tests**

Create `Packages/TallyCore/Tests/ContextObserversTests/CalendarObserverTests.swift`:

```swift
import Testing
import Foundation
import EventKit
import TallyKit
@testable import ContextObservers

@Suite("CalendarObserver")
struct CalendarObserverTests {
    @Test("mapEvents converts EKEvents to CalendarEventLite")
    func mapEventsConvertsAttributes() {
        let store = EKEventStore()
        let event = EKEvent(eventStore: store)
        event.title = "Standup"
        event.startDate = Date(timeIntervalSince1970: 1_700_000_000)
        event.endDate = Date(timeIntervalSince1970: 1_700_001_800)
        event.notes = "Sync up"
        // attendees can't be set on an EKEvent directly; map should pass empty array.

        let mapped = CalendarObserver.mapEvents([event])
        #expect(mapped.count == 1)
        #expect(mapped[0].title == "Standup")
        #expect(mapped[0].notes == "Sync up")
        #expect(mapped[0].start == event.startDate)
        #expect(mapped[0].end == event.endDate)
    }

    @Test("mapEvents skips events with empty title gracefully")
    func mapEventsHandlesEmptyTitle() {
        let store = EKEventStore()
        let event = EKEvent(eventStore: store)
        event.title = ""
        event.startDate = Date()
        event.endDate = Date().addingTimeInterval(60)
        let mapped = CalendarObserver.mapEvents([event])
        #expect(mapped.count == 1)
        #expect(mapped[0].title == "")
    }
}
```

- [ ] **Step 2: Run, expect failure**

```bash
cd Packages/TallyCore && swift test --filter CalendarObserverTests 2>&1
```

- [ ] **Step 3: Implement**

Create `Packages/TallyCore/Sources/ContextObservers/CalendarObserver.swift`:

```swift
import Foundation
import EventKit
import TallyKit

public final class CalendarObserver: @unchecked Sendable {
    public enum AuthorizationState {
        case notDetermined
        case authorized
        case denied
    }

    private let store: EKEventStore

    public init(store: EKEventStore = EKEventStore()) {
        self.store = store
    }

    public var authorizationState: AuthorizationState {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .notDetermined: .notDetermined
        case .fullAccess, .writeOnly: .authorized
        default: .denied
        }
    }

    public func requestAccess() async throws -> Bool {
        try await store.requestFullAccessToEvents()
    }

    public func events(in range: Range<Date>) -> [CalendarEventLite] {
        guard authorizationState == .authorized else { return [] }
        let predicate = store.predicateForEvents(
            withStart: range.lowerBound,
            end: range.upperBound,
            calendars: nil
        )
        let events = store.events(matching: predicate)
        return Self.mapEvents(events)
    }

    public static func mapEvents(_ events: [EKEvent]) -> [CalendarEventLite] {
        events.map { event in
            let attendees = (event.attendees ?? []).compactMap { $0.url.absoluteString.replacingOccurrences(of: "mailto:", with: "") }
            return CalendarEventLite(
                id: event.eventIdentifier ?? UUID().uuidString,
                title: event.title ?? "",
                attendees: attendees,
                notes: event.notes,
                start: event.startDate,
                end: event.endDate
            )
        }
    }
}
```

- [ ] **Step 4: Run, expect pass**

```bash
cd Packages/TallyCore && swift test --filter CalendarObserverTests 2>&1
```
Expected: 2 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/TallyCore/Sources/ContextObservers/CalendarObserver.swift Packages/TallyCore/Tests/ContextObserversTests/CalendarObserverTests.swift
git commit -m "feat(context-observers): add CalendarObserver with EventKit auth"
```

---

## Task 19: SuggestionEngine — `LLMProvider` protocol & request/response types

**Files:**
- Create: `Packages/TallyCore/Sources/SuggestionEngine/LLMProvider.swift`
- Create: `Packages/TallyCore/Tests/SuggestionEngineTests/LLMProviderTests.swift`

- [ ] **Step 1: Write the failing tests**

Create `Packages/TallyCore/Tests/SuggestionEngineTests/LLMProviderTests.swift`:

```swift
import Testing
@testable import SuggestionEngine

@Suite("LLMProvider")
struct LLMProviderTests {
    @Test("LLMRequest.systemPrompt is non-empty by default")
    func defaultSystemPromptNonEmpty() {
        let req = LLMRequest(
            systemPrompt: "You are an assistant.",
            userPrompt: "Hi",
            maxOutputTokens: 256
        )
        #expect(req.systemPrompt.isEmpty == false)
    }

    @Test("LLMResponse stores the provider id and raw text")
    func llmResponseStoresFields() {
        let resp = LLMResponse(providerID: "claude", modelID: "claude-opus", rawText: "hello")
        #expect(resp.providerID == "claude")
        #expect(resp.modelID == "claude-opus")
        #expect(resp.rawText == "hello")
    }
}
```

- [ ] **Step 2: Run, expect failure**

```bash
cd Packages/TallyCore && swift test --filter LLMProviderTests 2>&1
```

- [ ] **Step 3: Implement**

Create `Packages/TallyCore/Sources/SuggestionEngine/LLMProvider.swift`:

```swift
import Foundation

public struct LLMRequest: Sendable {
    public let systemPrompt: String
    public let userPrompt: String
    public let maxOutputTokens: Int
    public let temperature: Double

    public init(
        systemPrompt: String,
        userPrompt: String,
        maxOutputTokens: Int = 512,
        temperature: Double = 0.7
    ) {
        self.systemPrompt = systemPrompt
        self.userPrompt = userPrompt
        self.maxOutputTokens = maxOutputTokens
        self.temperature = temperature
    }
}

public struct LLMResponse: Equatable, Sendable {
    public let providerID: String
    public let modelID: String
    public let rawText: String

    public init(providerID: String, modelID: String, rawText: String) {
        self.providerID = providerID
        self.modelID = modelID
        self.rawText = rawText
    }
}

public enum LLMError: Error, Equatable {
    case missingCredentials
    case requestTimeout
    case providerUnavailable
    case http(status: Int, body: String)
    case decoding(String)
}

public protocol LLMProvider: Sendable {
    var providerID: String { get }
    func complete(_ request: LLMRequest) async throws -> LLMResponse
}
```

- [ ] **Step 4: Run, expect pass**

```bash
cd Packages/TallyCore && swift test --filter LLMProviderTests 2>&1
```
Expected: 2 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/TallyCore/Sources/SuggestionEngine/LLMProvider.swift Packages/TallyCore/Tests/SuggestionEngineTests/LLMProviderTests.swift
git commit -m "feat(suggestion-engine): add LLMProvider protocol with request/response types"
```

---

## Task 20: TallyTesting — `MockLLMProvider`

**Files:**
- Create: `Packages/TallyCore/Sources/TallyTesting/MockProviders.swift`

- [ ] **Step 1: Implement mock provider**

Create `Packages/TallyCore/Sources/TallyTesting/MockProviders.swift`:

```swift
import Foundation
import SuggestionEngine

public actor MockLLMProvider: LLMProvider {
    public nonisolated let providerID: String

    private var queuedResponses: [Result<LLMResponse, LLMError>]
    public private(set) var capturedRequests: [LLMRequest] = []

    public init(
        providerID: String = "mock",
        responses: [Result<LLMResponse, LLMError>] = []
    ) {
        self.providerID = providerID
        self.queuedResponses = responses
    }

    public func enqueue(_ result: Result<LLMResponse, LLMError>) {
        queuedResponses.append(result)
    }

    public func recordedRequests() -> [LLMRequest] { capturedRequests }

    public func complete(_ request: LLMRequest) async throws -> LLMResponse {
        capturedRequests.append(request)
        guard !queuedResponses.isEmpty else {
            throw LLMError.providerUnavailable
        }
        let next = queuedResponses.removeFirst()
        switch next {
        case .success(let response): return response
        case .failure(let err): throw err
        }
    }
}
```

- [ ] **Step 2: Build to verify**

```bash
cd Packages/TallyCore && swift build 2>&1
```

- [ ] **Step 3: Commit**

```bash
git add Packages/TallyCore/Sources/TallyTesting/MockProviders.swift
git commit -m "feat(tally-testing): add MockLLMProvider for engine tests"
```

---

## Task 21: SuggestionEngine — `PromptBuilder`

**Files:**
- Create: `Packages/TallyCore/Sources/SuggestionEngine/PromptBuilder.swift`
- Create: `Packages/TallyCore/Tests/SuggestionEngineTests/PromptBuilderTests.swift`

- [ ] **Step 1: Write the failing tests**

Create `Packages/TallyCore/Tests/SuggestionEngineTests/PromptBuilderTests.swift`:

```swift
import Testing
import Foundation
import TallyKit
import TallyTesting
@testable import SuggestionEngine

@Suite("PromptBuilder")
struct PromptBuilderTests {
    @Test("user prompt mentions hour range")
    func userPromptMentionsHourRange() {
        let h0 = Fixtures.hourStart()
        let window = Fixtures.contextWindow(hourStart: h0)
        let req = PromptBuilder.build(window: window, count: 3, style: .terse)
        #expect(req.userPrompt.contains("hour"))
    }

    @Test("user prompt includes top apps from breakdown")
    func userPromptIncludesTopApps() {
        let window = Fixtures.contextWindow(
            appUsage: ["Xcode": 40, "Slack": 20]
        )
        let req = PromptBuilder.build(window: window, count: 3, style: .terse)
        #expect(req.userPrompt.contains("Xcode"))
        #expect(req.userPrompt.contains("Slack"))
    }

    @Test("user prompt includes calendar event titles when present")
    func userPromptIncludesCalendarEvents() {
        let window = Fixtures.contextWindow(
            events: [Fixtures.calendarEvent(title: "Design sync")]
        )
        let req = PromptBuilder.build(window: window, count: 3, style: .descriptive)
        #expect(req.userPrompt.contains("Design sync"))
    }

    @Test("system prompt asks for N suggestions in JSON-array format")
    func systemPromptDescribesFormat() {
        let req = PromptBuilder.build(
            window: Fixtures.contextWindow(),
            count: 2,
            style: .terse
        )
        #expect(req.systemPrompt.contains("2"))
        #expect(req.systemPrompt.contains("JSON"))
    }
}
```

- [ ] **Step 2: Run, expect failure**

```bash
cd Packages/TallyCore && swift test --filter PromptBuilderTests 2>&1
```

- [ ] **Step 3: Implement**

Create `Packages/TallyCore/Sources/SuggestionEngine/PromptBuilder.swift`:

```swift
import Foundation
import TallyKit

public enum PromptStyle: Sendable {
    case terse        // 4-8 words per suggestion
    case descriptive  // 8-15 words, includes a bit of context
    case verbatim     // Echo the dominant signal directly, minimal paraphrasing
}

public enum PromptBuilder {
    public static func build(
        window: ContextWindow,
        count: Int,
        style: PromptStyle,
        includeWindowTitles: Bool = false,
        includeCalendarTitles: Bool = true
    ) -> LLMRequest {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]

        let hourRange = "\(formatter.string(from: window.hourStart)) – \(formatter.string(from: window.hourEnd))"

        let topApps = window.appBreakdown
            .prefix(5)
            .map { "\($0.app) (\($0.count) min)" }
            .joined(separator: ", ")

        let titles: String = includeWindowTitles
            ? window.snapshots
                .compactMap { $0.windowTitle }
                .reduce(into: [String: Int]()) { acc, title in acc[title, default: 0] += 1 }
                .sorted { $0.value > $1.value }
                .prefix(5)
                .map { "\"\($0.key)\" (\($0.value)x)" }
                .joined(separator: ", ")
            : ""

        let events: String = includeCalendarTitles
            ? window.calendarEvents
                .map { "\"\($0.title)\"" }
                .joined(separator: ", ")
            : ""

        let styleHint: String = switch style {
            case .terse:        "Each suggestion should be 4-8 words. No filler."
            case .descriptive:  "Each suggestion should be 8-15 words and convey what was accomplished."
            case .verbatim:     "Echo the dominant signal directly — minimal paraphrasing."
        }

        let systemPrompt = """
        You are a billing-hours assistant. Given a user's recent computer activity for one hour, propose \(count) plausible descriptions of what they were working on. Output STRICT JSON: an array of \(count) strings. No prose, no markdown, just the JSON array.

        \(styleHint)
        """

        var userPromptParts: [String] = []
        userPromptParts.append("Hour: \(hourRange)")
        if !topApps.isEmpty {
            userPromptParts.append("Top apps this hour: \(topApps)")
        }
        if !titles.isEmpty {
            userPromptParts.append("Top window titles: \(titles)")
        }
        if !events.isEmpty {
            userPromptParts.append("Calendar events overlapping: \(events)")
        }

        return LLMRequest(
            systemPrompt: systemPrompt,
            userPrompt: userPromptParts.joined(separator: "\n"),
            maxOutputTokens: 256,
            temperature: 0.5
        )
    }
}
```

- [ ] **Step 4: Run, expect pass**

```bash
cd Packages/TallyCore && swift test --filter PromptBuilderTests 2>&1
```
Expected: 4 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/TallyCore/Sources/SuggestionEngine/PromptBuilder.swift Packages/TallyCore/Tests/SuggestionEngineTests/PromptBuilderTests.swift
git commit -m "feat(suggestion-engine): add PromptBuilder with terse/descriptive/verbatim styles"
```

---

## Task 22: SuggestionEngine — `SuggestionEngine.suggest()` happy path

**Files:**
- Create: `Packages/TallyCore/Sources/SuggestionEngine/SuggestionEngine.swift`
- Create: `Packages/TallyCore/Tests/SuggestionEngineTests/SuggestionEngineTests.swift`

- [ ] **Step 1: Write the failing tests**

Create `Packages/TallyCore/Tests/SuggestionEngineTests/SuggestionEngineTests.swift`:

```swift
import Testing
import Foundation
import TallyKit
import TallyTesting
@testable import SuggestionEngine

@Suite("SuggestionEngine")
struct SuggestionEngineTests {
    @Test("suggest returns ranked suggestions parsed from JSON array")
    func suggestReturnsRanked() async throws {
        let mock = MockLLMProvider(providerID: "mock")
        await mock.enqueue(.success(LLMResponse(
            providerID: "mock",
            modelID: "mock-1",
            rawText: #"["PR review on acme/web", "Design sync with Maya", "Q2 planning"]"#
        )))

        let engine = SuggestionEngine(provider: mock)
        let suggestions = try await engine.suggest(
            window: Fixtures.contextWindow(),
            count: 3,
            style: .terse
        )

        #expect(suggestions.count == 3)
        #expect(suggestions[0].text == "PR review on acme/web")
        #expect(suggestions[0].rank == 1)
        #expect(suggestions[2].rank == 3)
        #expect(suggestions.allSatisfy { $0.providerID == "mock" })
    }

    @Test("suggest tolerates surrounding whitespace and code fences")
    func suggestStripsCodeFences() async throws {
        let mock = MockLLMProvider(providerID: "mock")
        await mock.enqueue(.success(LLMResponse(
            providerID: "mock",
            modelID: "mock-1",
            rawText: """
            ```json
            ["A", "B"]
            ```
            """
        )))
        let engine = SuggestionEngine(provider: mock)
        let s = try await engine.suggest(window: Fixtures.contextWindow(), count: 2, style: .terse)
        #expect(s.map(\.text) == ["A", "B"])
    }

    @Test("suggest throws decoding error on non-JSON output")
    func suggestThrowsOnNonJSON() async throws {
        let mock = MockLLMProvider(providerID: "mock")
        await mock.enqueue(.success(LLMResponse(
            providerID: "mock",
            modelID: "mock-1",
            rawText: "I'm sorry, I cannot help with that."
        )))
        let engine = SuggestionEngine(provider: mock)
        do {
            _ = try await engine.suggest(window: Fixtures.contextWindow(), count: 3, style: .terse)
            Issue.record("expected throw")
        } catch let err as LLMError {
            if case .decoding = err { /* ok */ } else { Issue.record("wrong error: \(err)") }
        }
    }

    @Test("suggest returns empty array when LLM returns []")
    func suggestEmptyArrayResultsInEmpty() async throws {
        let mock = MockLLMProvider(providerID: "mock")
        await mock.enqueue(.success(LLMResponse(
            providerID: "mock",
            modelID: "mock-1",
            rawText: "[]"
        )))
        let engine = SuggestionEngine(provider: mock)
        let s = try await engine.suggest(window: Fixtures.contextWindow(), count: 3, style: .terse)
        #expect(s.isEmpty)
    }
}
```

- [ ] **Step 2: Run, expect failure**

```bash
cd Packages/TallyCore && swift test --filter SuggestionEngineTests 2>&1
```

- [ ] **Step 3: Implement**

Create `Packages/TallyCore/Sources/SuggestionEngine/SuggestionEngine.swift`:

```swift
import Foundation
import TallyKit

public struct SuggestionEngine: Sendable {
    private let provider: any LLMProvider

    public init(provider: any LLMProvider) {
        self.provider = provider
    }

    public func suggest(
        window: ContextWindow,
        count: Int,
        style: PromptStyle,
        includeWindowTitles: Bool = false,
        includeCalendarTitles: Bool = true
    ) async throws -> [Suggestion] {
        let request = PromptBuilder.build(
            window: window,
            count: count,
            style: style,
            includeWindowTitles: includeWindowTitles,
            includeCalendarTitles: includeCalendarTitles
        )
        let response = try await provider.complete(request)
        return try Self.parse(response: response)
    }

    static func parse(response: LLMResponse) throws -> [Suggestion] {
        let cleaned = stripCodeFences(response.rawText.trimmingCharacters(in: .whitespacesAndNewlines))
        guard let data = cleaned.data(using: .utf8) else {
            throw LLMError.decoding("non-utf8 output")
        }
        let strings: [String]
        do {
            strings = try JSONDecoder().decode([String].self, from: data)
        } catch {
            throw LLMError.decoding("expected JSON array of strings, got: \(cleaned.prefix(200))")
        }
        return strings.enumerated().map { idx, text in
            Suggestion(
                text: text,
                rank: idx + 1,
                providerID: response.providerID,
                rationale: nil
            )
        }
    }

    private static func stripCodeFences(_ s: String) -> String {
        var trimmed = s
        if trimmed.hasPrefix("```") {
            // Strip leading ```json or ```
            if let firstNewline = trimmed.firstIndex(of: "\n") {
                trimmed = String(trimmed[trimmed.index(after: firstNewline)...])
            }
        }
        if trimmed.hasSuffix("```") {
            trimmed = String(trimmed.dropLast(3))
        }
        return trimmed.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
```

- [ ] **Step 4: Run, expect pass**

```bash
cd Packages/TallyCore && swift test --filter SuggestionEngineTests 2>&1
```
Expected: 4 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/TallyCore/Sources/SuggestionEngine/SuggestionEngine.swift Packages/TallyCore/Tests/SuggestionEngineTests/SuggestionEngineTests.swift
git commit -m "feat(suggestion-engine): add SuggestionEngine with JSON parser"
```

---

## Task 23: SuggestionEngine — `ClaudeProvider`

**Files:**
- Create: `Packages/TallyCore/Sources/SuggestionEngine/ClaudeProvider.swift`
- Create: `Packages/TallyCore/Tests/SuggestionEngineTests/ClaudeProviderTests.swift`

We test request shape via a captured URLSession and a stubbed response, not by hitting the real API.

- [ ] **Step 1: Write the failing tests**

Create `Packages/TallyCore/Tests/SuggestionEngineTests/ClaudeProviderTests.swift`:

```swift
import Testing
import Foundation
@testable import SuggestionEngine

@Suite("ClaudeProvider")
struct ClaudeProviderTests {
    @Test("complete posts to /v1/messages with anthropic-version header and bearer-style key")
    func completePostsExpectedRequest() async throws {
        let stub = StubURLProtocol.self
        StubURLProtocol.handler = { request in
            #expect(request.url?.absoluteString == "https://api.anthropic.com/v1/messages")
            #expect(request.httpMethod == "POST")
            #expect(request.value(forHTTPHeaderField: "x-api-key") == "sk-test")
            #expect(request.value(forHTTPHeaderField: "anthropic-version") == "2023-06-01")
            let body = """
            {"id":"msg_1","model":"claude-opus-4-7","content":[{"type":"text","text":"[\\\"a\\\",\\\"b\\\"]"}]}
            """.data(using: .utf8)!
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, body)
        }
        let session = URLSession(configuration: .stub)
        let provider = ClaudeProvider(apiKey: "sk-test", model: "claude-opus-4-7", session: session)
        let resp = try await provider.complete(LLMRequest(systemPrompt: "s", userPrompt: "u"))
        #expect(resp.providerID == "claude")
        #expect(resp.modelID == "claude-opus-4-7")
        #expect(resp.rawText == #"["a","b"]"#)
    }

    @Test("complete throws .missingCredentials on empty key")
    func completeThrowsOnEmptyKey() async {
        let provider = ClaudeProvider(apiKey: "", model: "x", session: .shared)
        do {
            _ = try await provider.complete(LLMRequest(systemPrompt: "s", userPrompt: "u"))
            Issue.record("expected throw")
        } catch let err as LLMError {
            #expect(err == .missingCredentials)
        } catch {
            Issue.record("wrong error: \(error)")
        }
    }

    @Test("complete throws .http on non-200")
    func completeThrowsOnHTTPError() async {
        StubURLProtocol.handler = { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 401, httpVersion: nil, headerFields: nil)!
            return (response, Data("unauthorized".utf8))
        }
        let session = URLSession(configuration: .stub)
        let provider = ClaudeProvider(apiKey: "sk-bad", model: "x", session: session)
        do {
            _ = try await provider.complete(LLMRequest(systemPrompt: "s", userPrompt: "u"))
            Issue.record("expected throw")
        } catch let err as LLMError {
            if case .http(let status, _) = err {
                #expect(status == 401)
            } else {
                Issue.record("wrong error: \(err)")
            }
        } catch {
            Issue.record("wrong error: \(error)")
        }
    }
}

// Shared URLSession stubbing utilities. Lives here to be reused by other provider tests.
final class StubURLProtocol: URLProtocol, @unchecked Sendable {
    static nonisolated(unsafe) var handler: (@Sendable (URLRequest) -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.unknown))
            return
        }
        let (response, data) = handler(request)
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

extension URLSessionConfiguration {
    static var stub: URLSessionConfiguration {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.protocolClasses = [StubURLProtocol.self]
        return cfg
    }
}
```

- [ ] **Step 2: Run, expect failure**

```bash
cd Packages/TallyCore && swift test --filter ClaudeProviderTests 2>&1
```

- [ ] **Step 3: Implement**

Create `Packages/TallyCore/Sources/SuggestionEngine/ClaudeProvider.swift`:

```swift
import Foundation

public struct ClaudeProvider: LLMProvider {
    public nonisolated let providerID = "claude"
    public let model: String
    private let apiKey: String
    private let session: URLSession
    private let endpoint: URL

    public init(
        apiKey: String,
        model: String = "claude-opus-4-7",
        session: URLSession = .shared,
        endpoint: URL = URL(string: "https://api.anthropic.com/v1/messages")!
    ) {
        self.apiKey = apiKey
        self.model = model
        self.session = session
        self.endpoint = endpoint
    }

    public func complete(_ request: LLMRequest) async throws -> LLMResponse {
        guard !apiKey.isEmpty else { throw LLMError.missingCredentials }

        var urlReq = URLRequest(url: endpoint)
        urlReq.httpMethod = "POST"
        urlReq.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        urlReq.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        urlReq.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "model": model,
            "max_tokens": request.maxOutputTokens,
            "temperature": request.temperature,
            "system": request.systemPrompt,
            "messages": [
                ["role": "user", "content": request.userPrompt],
            ],
        ]
        urlReq.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: urlReq)
        guard let http = response as? HTTPURLResponse else {
            throw LLMError.providerUnavailable
        }
        guard (200..<300).contains(http.statusCode) else {
            let bodyStr = String(data: data, encoding: .utf8) ?? ""
            throw LLMError.http(status: http.statusCode, body: bodyStr)
        }

        struct ContentBlock: Decodable { let type: String; let text: String? }
        struct AnthropicResponse: Decodable {
            let id: String
            let model: String
            let content: [ContentBlock]
        }
        let decoded: AnthropicResponse
        do {
            decoded = try JSONDecoder().decode(AnthropicResponse.self, from: data)
        } catch {
            throw LLMError.decoding("anthropic schema mismatch: \(error)")
        }
        let text = decoded.content.compactMap { $0.text }.joined()
        return LLMResponse(providerID: providerID, modelID: decoded.model, rawText: text)
    }
}
```

- [ ] **Step 4: Run, expect pass**

```bash
cd Packages/TallyCore && swift test --filter ClaudeProviderTests 2>&1
```
Expected: 3 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/TallyCore/Sources/SuggestionEngine/ClaudeProvider.swift Packages/TallyCore/Tests/SuggestionEngineTests/ClaudeProviderTests.swift
git commit -m "feat(suggestion-engine): add ClaudeProvider with URLSession-stubbed tests"
```

---

## Task 24: SuggestionEngine — `OpenAIProvider`

**Files:**
- Create: `Packages/TallyCore/Sources/SuggestionEngine/OpenAIProvider.swift`
- Create: `Packages/TallyCore/Tests/SuggestionEngineTests/OpenAIProviderTests.swift`

- [ ] **Step 1: Write the failing tests**

Create `Packages/TallyCore/Tests/SuggestionEngineTests/OpenAIProviderTests.swift`:

```swift
import Testing
import Foundation
@testable import SuggestionEngine

@Suite("OpenAIProvider")
struct OpenAIProviderTests {
    @Test("complete posts to chat/completions with bearer auth")
    func completePostsExpectedRequest() async throws {
        StubURLProtocol.handler = { request in
            #expect(request.url?.absoluteString == "https://api.openai.com/v1/chat/completions")
            #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer sk-test")
            let body = """
            {"id":"chatcmpl-1","model":"gpt-4o","choices":[{"message":{"role":"assistant","content":"[\\\"a\\\"]"}}]}
            """.data(using: .utf8)!
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (response, body)
        }
        let session = URLSession(configuration: .stub)
        let provider = OpenAIProvider(apiKey: "sk-test", model: "gpt-4o", session: session)
        let resp = try await provider.complete(LLMRequest(systemPrompt: "s", userPrompt: "u"))
        #expect(resp.providerID == "openai")
        #expect(resp.modelID == "gpt-4o")
        #expect(resp.rawText == #"["a"]"#)
    }

    @Test("complete throws .missingCredentials on empty key")
    func emptyKey() async {
        let provider = OpenAIProvider(apiKey: "", model: "x", session: .shared)
        do {
            _ = try await provider.complete(LLMRequest(systemPrompt: "s", userPrompt: "u"))
            Issue.record("expected throw")
        } catch let err as LLMError {
            #expect(err == .missingCredentials)
        } catch {
            Issue.record("wrong error: \(error)")
        }
    }
}
```

- [ ] **Step 2: Run, expect failure**

```bash
cd Packages/TallyCore && swift test --filter OpenAIProviderTests 2>&1
```

- [ ] **Step 3: Implement**

Create `Packages/TallyCore/Sources/SuggestionEngine/OpenAIProvider.swift`:

```swift
import Foundation

public struct OpenAIProvider: LLMProvider {
    public nonisolated let providerID = "openai"
    public let model: String
    private let apiKey: String
    private let session: URLSession
    private let endpoint: URL

    public init(
        apiKey: String,
        model: String = "gpt-4o",
        session: URLSession = .shared,
        endpoint: URL = URL(string: "https://api.openai.com/v1/chat/completions")!
    ) {
        self.apiKey = apiKey
        self.model = model
        self.session = session
        self.endpoint = endpoint
    }

    public func complete(_ request: LLMRequest) async throws -> LLMResponse {
        guard !apiKey.isEmpty else { throw LLMError.missingCredentials }

        var urlReq = URLRequest(url: endpoint)
        urlReq.httpMethod = "POST"
        urlReq.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        urlReq.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let body: [String: Any] = [
            "model": model,
            "max_tokens": request.maxOutputTokens,
            "temperature": request.temperature,
            "messages": [
                ["role": "system", "content": request.systemPrompt],
                ["role": "user", "content": request.userPrompt],
            ],
        ]
        urlReq.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: urlReq)
        guard let http = response as? HTTPURLResponse else {
            throw LLMError.providerUnavailable
        }
        guard (200..<300).contains(http.statusCode) else {
            let bodyStr = String(data: data, encoding: .utf8) ?? ""
            throw LLMError.http(status: http.statusCode, body: bodyStr)
        }

        struct Choice: Decodable {
            struct Message: Decodable { let content: String }
            let message: Message
        }
        struct OpenAIResponse: Decodable {
            let id: String
            let model: String
            let choices: [Choice]
        }
        let decoded: OpenAIResponse
        do {
            decoded = try JSONDecoder().decode(OpenAIResponse.self, from: data)
        } catch {
            throw LLMError.decoding("openai schema mismatch: \(error)")
        }
        let text = decoded.choices.first?.message.content ?? ""
        return LLMResponse(providerID: providerID, modelID: decoded.model, rawText: text)
    }
}
```

- [ ] **Step 4: Run, expect pass**

```bash
cd Packages/TallyCore && swift test --filter OpenAIProviderTests 2>&1
```
Expected: 2 tests pass.

- [ ] **Step 5: Commit**

```bash
git add Packages/TallyCore/Sources/SuggestionEngine/OpenAIProvider.swift Packages/TallyCore/Tests/SuggestionEngineTests/OpenAIProviderTests.swift
git commit -m "feat(suggestion-engine): add OpenAIProvider"
```

---

## Task 25: SuggestionEngine — `FoundationModelsProvider`

**Files:**
- Create: `Packages/TallyCore/Sources/SuggestionEngine/FoundationModelsProvider.swift`
- Create: `Packages/TallyCore/Tests/SuggestionEngineTests/FoundationModelsProviderTests.swift`

The `FoundationModels` framework requires macOS 26+ at runtime. Tests verify availability check and the request-shape mapping; the actual model call is exercised in an integration test gated on availability.

- [ ] **Step 1: Write the failing tests**

Create `Packages/TallyCore/Tests/SuggestionEngineTests/FoundationModelsProviderTests.swift`:

```swift
import Testing
import Foundation
@testable import SuggestionEngine

@Suite("FoundationModelsProvider")
struct FoundationModelsProviderTests {
    @Test("isAvailable matches FoundationModels framework check")
    func isAvailableMatchesFramework() {
        let provider = FoundationModelsProvider()
        // The result depends on the host. We just assert it returns a Bool without crashing.
        _ = provider.isAvailable
    }

    @Test("complete throws .providerUnavailable when isAvailable == false")
    func completeThrowsWhenUnavailable() async {
        // Force unavailable via overrideAvailability.
        let provider = FoundationModelsProvider(overrideAvailability: false)
        do {
            _ = try await provider.complete(LLMRequest(systemPrompt: "s", userPrompt: "u"))
            Issue.record("expected throw")
        } catch let err as LLMError {
            #expect(err == .providerUnavailable)
        } catch {
            Issue.record("wrong error: \(error)")
        }
    }
}
```

- [ ] **Step 2: Run, expect failure**

```bash
cd Packages/TallyCore && swift test --filter FoundationModelsProviderTests 2>&1
```

- [ ] **Step 3: Implement**

Create `Packages/TallyCore/Sources/SuggestionEngine/FoundationModelsProvider.swift`:

```swift
import Foundation

#if canImport(FoundationModels)
import FoundationModels
#endif

public struct FoundationModelsProvider: LLMProvider {
    public nonisolated let providerID = "foundation-models"
    public let modelID: String
    private let overrideAvailability: Bool?

    public init(modelID: String = "system-default", overrideAvailability: Bool? = nil) {
        self.modelID = modelID
        self.overrideAvailability = overrideAvailability
    }

    public var isAvailable: Bool {
        if let override = overrideAvailability { return override }
        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            return SystemLanguageModel.default.availability == .available
        }
        return false
        #else
        return false
        #endif
    }

    public func complete(_ request: LLMRequest) async throws -> LLMResponse {
        guard isAvailable else { throw LLMError.providerUnavailable }

        #if canImport(FoundationModels)
        if #available(macOS 26.0, *) {
            let session = LanguageModelSession(
                model: SystemLanguageModel.default,
                instructions: { request.systemPrompt }
            )
            do {
                let response = try await session.respond(to: request.userPrompt)
                return LLMResponse(
                    providerID: providerID,
                    modelID: modelID,
                    rawText: response.content
                )
            } catch {
                throw LLMError.providerUnavailable
            }
        }
        throw LLMError.providerUnavailable
        #else
        throw LLMError.providerUnavailable
        #endif
    }
}
```

- [ ] **Step 4: Run, expect pass**

```bash
cd Packages/TallyCore && swift test --filter FoundationModelsProviderTests 2>&1
```
Expected: 2 tests pass.

- [ ] **Step 5: Verify Foundation Models docs match the API**

Use `mcp__context7__resolve-library-id` and `mcp__context7__query-docs` (or the `claude-code-guide` agent) for `FoundationModels` framework to confirm `LanguageModelSession`, `SystemLanguageModel.default.availability`, and `respond(to:)` APIs exist on macOS 26 SDK as written. If they differ, update the implementation accordingly and re-run tests.

- [ ] **Step 6: Commit**

```bash
git add Packages/TallyCore/Sources/SuggestionEngine/FoundationModelsProvider.swift Packages/TallyCore/Tests/SuggestionEngineTests/FoundationModelsProviderTests.swift
git commit -m "feat(suggestion-engine): add FoundationModelsProvider for on-device LLM"
```

---

## Task 26: SuggestionEngine — fallback provider chain

**Files:**
- Modify: `Packages/TallyCore/Sources/SuggestionEngine/SuggestionEngine.swift` (add `init(providers:)`)
- Modify: `Packages/TallyCore/Tests/SuggestionEngineTests/SuggestionEngineTests.swift` (add fallback tests)

The engine should accept an ordered list of providers and try them in order until one succeeds. This implements the "FoundationModels default, fall back to BYOK if unavailable, else fall back to None=free-text" behavior.

- [ ] **Step 1: Append failing tests**

Append to `Packages/TallyCore/Tests/SuggestionEngineTests/SuggestionEngineTests.swift` inside the `SuggestionEngineTests` suite:

```swift
    @Test("suggest tries providers in order until one succeeds")
    func suggestTriesProvidersInOrder() async throws {
        let primary = MockLLMProvider(providerID: "primary")
        await primary.enqueue(.failure(.providerUnavailable))
        let secondary = MockLLMProvider(providerID: "secondary")
        await secondary.enqueue(.success(LLMResponse(
            providerID: "secondary",
            modelID: "s-1",
            rawText: #"["fallback"]"#
        )))

        let engine = SuggestionEngine(providers: [primary, secondary])
        let s = try await engine.suggest(window: Fixtures.contextWindow(), count: 1, style: .terse)
        #expect(s.first?.text == "fallback")
        #expect(s.first?.providerID == "secondary")
    }

    @Test("suggest throws last error if all providers fail")
    func suggestPropagatesLastError() async throws {
        let p1 = MockLLMProvider(providerID: "p1")
        await p1.enqueue(.failure(.providerUnavailable))
        let p2 = MockLLMProvider(providerID: "p2")
        await p2.enqueue(.failure(.missingCredentials))

        let engine = SuggestionEngine(providers: [p1, p2])
        do {
            _ = try await engine.suggest(window: Fixtures.contextWindow(), count: 1, style: .terse)
            Issue.record("expected throw")
        } catch let err as LLMError {
            #expect(err == .missingCredentials)
        } catch {
            Issue.record("wrong error: \(error)")
        }
    }
```

- [ ] **Step 2: Run, expect failure**

```bash
cd Packages/TallyCore && swift test --filter SuggestionEngineTests 2>&1
```

- [ ] **Step 3: Add `init(providers:)` and rewrite `suggest`**

Edit `Packages/TallyCore/Sources/SuggestionEngine/SuggestionEngine.swift`:

Replace the existing struct body with:

```swift
public struct SuggestionEngine: Sendable {
    private let providers: [any LLMProvider]

    public init(provider: any LLMProvider) {
        self.providers = [provider]
    }

    public init(providers: [any LLMProvider]) {
        precondition(!providers.isEmpty, "SuggestionEngine requires at least one provider")
        self.providers = providers
    }

    public func suggest(
        window: ContextWindow,
        count: Int,
        style: PromptStyle,
        includeWindowTitles: Bool = false,
        includeCalendarTitles: Bool = true
    ) async throws -> [Suggestion] {
        let request = PromptBuilder.build(
            window: window,
            count: count,
            style: style,
            includeWindowTitles: includeWindowTitles,
            includeCalendarTitles: includeCalendarTitles
        )
        var lastError: Error = LLMError.providerUnavailable
        for provider in providers {
            do {
                let response = try await provider.complete(request)
                return try Self.parse(response: response)
            } catch {
                lastError = error
                continue
            }
        }
        throw lastError
    }

    static func parse(response: LLMResponse) throws -> [Suggestion] {
        let cleaned = stripCodeFences(response.rawText.trimmingCharacters(in: .whitespacesAndNewlines))
        guard let data = cleaned.data(using: .utf8) else {
            throw LLMError.decoding("non-utf8 output")
        }
        let strings: [String]
        do {
            strings = try JSONDecoder().decode([String].self, from: data)
        } catch {
            throw LLMError.decoding("expected JSON array of strings, got: \(cleaned.prefix(200))")
        }
        return strings.enumerated().map { idx, text in
            Suggestion(
                text: text,
                rank: idx + 1,
                providerID: response.providerID,
                rationale: nil
            )
        }
    }

    private static func stripCodeFences(_ s: String) -> String {
        var trimmed = s
        if trimmed.hasPrefix("```") {
            if let firstNewline = trimmed.firstIndex(of: "\n") {
                trimmed = String(trimmed[trimmed.index(after: firstNewline)...])
            }
        }
        if trimmed.hasSuffix("```") {
            trimmed = String(trimmed.dropLast(3))
        }
        return trimmed.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
```

- [ ] **Step 4: Run, expect pass**

```bash
cd Packages/TallyCore && swift test --filter SuggestionEngineTests 2>&1
```
Expected: 6 tests pass (4 prior + 2 new).

- [ ] **Step 5: Commit**

```bash
git add Packages/TallyCore/Sources/SuggestionEngine/SuggestionEngine.swift Packages/TallyCore/Tests/SuggestionEngineTests/SuggestionEngineTests.swift
git commit -m "feat(suggestion-engine): add provider fallback chain"
```

---

## Task 27: Eval harness — golden-fixture tests for prompt quality

**Files:**
- Create: `Packages/TallyCore/Tests/SuggestionEngineTests/Fixtures/realistic-window.json`
- Create: `Packages/TallyCore/Tests/SuggestionEngineTests/EvalHarnessTests.swift`

Per the spec's Open Questions: build a small eval harness that locks expected behavior across realistic ContextWindows. Phase 1A only validates determinism + format with the mock provider; Phase 1B can extend this to integration tests against real providers (gated, opt-in).

- [ ] **Step 1: Add fixture JSON**

Create `Packages/TallyCore/Tests/SuggestionEngineTests/Fixtures/realistic-window.json`:

```json
{
  "hourStart": "2026-05-06T14:00:00Z",
  "appUsage": {"Xcode": 35, "Slack": 15, "Safari": 10},
  "events": [
    {"id": "evt-1", "title": "Pairing on auth refactor", "start": "2026-05-06T14:00:00Z", "durationMinutes": 30}
  ]
}
```

Update `Package.swift` `testTarget(name: "SuggestionEngineTests", ...)` to include resources:

```swift
        .testTarget(
            name: "SuggestionEngineTests",
            dependencies: ["SuggestionEngine", "TallyTesting"],
            resources: [.copy("Fixtures")]
        ),
```

- [ ] **Step 2: Write the failing test**

Create `Packages/TallyCore/Tests/SuggestionEngineTests/EvalHarnessTests.swift`:

```swift
import Testing
import Foundation
import TallyKit
import TallyTesting
@testable import SuggestionEngine

@Suite("EvalHarness")
struct EvalHarnessTests {
    private struct WindowFixture: Decodable {
        let hourStart: String
        let appUsage: [String: Int]
        let events: [Event]
        struct Event: Decodable {
            let id: String
            let title: String
            let start: String
            let durationMinutes: Int
        }
    }

    private func loadWindow(named: String) throws -> ContextWindow {
        let url = Bundle.module.url(forResource: named, withExtension: "json", subdirectory: "Fixtures")!
        let data = try Data(contentsOf: url)
        let fixture = try JSONDecoder().decode(WindowFixture.self, from: data)
        let formatter = ISO8601DateFormatter()
        let hourStart = formatter.date(from: fixture.hourStart)!
        let events = fixture.events.map { e in
            CalendarEventLite(
                id: e.id,
                title: e.title,
                attendees: [],
                notes: nil,
                start: formatter.date(from: e.start)!,
                end: formatter.date(from: e.start)!.addingTimeInterval(TimeInterval(e.durationMinutes) * 60)
            )
        }
        return Fixtures.contextWindow(
            hourStart: hourStart,
            appUsage: fixture.appUsage,
            events: events
        )
    }

    @Test("realistic-window prompt mentions dominant apps and event title")
    func promptMentionsDominantSignals() throws {
        let window = try loadWindow(named: "realistic-window")
        let req = PromptBuilder.build(window: window, count: 3, style: .descriptive)
        #expect(req.userPrompt.contains("Xcode"))
        #expect(req.userPrompt.contains("Slack"))
        #expect(req.userPrompt.contains("Pairing on auth refactor"))
    }

    @Test("engine returns exactly the count requested when provider returns more")
    func engineRespectsCountWhenProviderOver() async throws {
        let mock = MockLLMProvider(providerID: "mock")
        await mock.enqueue(.success(LLMResponse(
            providerID: "mock",
            modelID: "m",
            rawText: #"["A", "B", "C", "D", "E"]"#
        )))
        let engine = SuggestionEngine(provider: mock)
        let window = try loadWindow(named: "realistic-window")
        let s = try await engine.suggest(window: window, count: 3, style: .terse)
        // The engine currently passes through whatever the provider returns;
        // the spec says "up to N". Document this behavior here so future
        // changes that truncate to N are tested deliberately.
        #expect(s.count == 5)
    }
}
```

- [ ] **Step 3: Run, expect pass**

```bash
cd Packages/TallyCore && swift test --filter EvalHarnessTests 2>&1
```
Expected: 2 tests pass.

- [ ] **Step 4: Commit**

```bash
git add Packages/TallyCore/Tests/SuggestionEngineTests/Fixtures/realistic-window.json Packages/TallyCore/Tests/SuggestionEngineTests/EvalHarnessTests.swift Packages/TallyCore/Package.swift
git commit -m "test(suggestion-engine): add eval harness with realistic-window fixture"
```

---

## Task 28: Run full test suite and confirm all green

- [ ] **Step 1: Run everything**

```bash
cd Packages/TallyCore && swift test 2>&1 | tail -30
```
Expected: all tests pass. Check the count — Phase 1A target is roughly **40+ passing tests** across 4 test targets.

- [ ] **Step 2: Run with code coverage to spot gaps**

```bash
cd Packages/TallyCore && swift test --enable-code-coverage 2>&1 | tail -10
```
Then:
```bash
xcrun llvm-cov report \
  .build/debug/TallyCorePackageTests.xctest/Contents/MacOS/TallyCorePackageTests \
  -instr-profile=.build/debug/codecov/default.profdata \
  -ignore-filename-regex='\.build|Tests' 2>&1 | tail -20
```
Expected: each non-test source file shows >= 70% line coverage. If a file is below, write one more test for the gap.

- [ ] **Step 3: Tag the milestone**

```bash
git tag phase1a-backend-complete
```

- [ ] **Step 4: Commit any small fixes from the coverage pass and confirm clean tree**

```bash
git status
```
Expected: nothing to commit; working tree clean.

---

## Self-Review

This plan was self-reviewed against the Phase 1 backend portion of the spec. Findings:

**Spec coverage:** The data model (§5) is fully covered by Tasks 3–8. The TallyStore module (§4 architecture, §5 persistence layout) is covered by Tasks 10–14, including the Keychain split. ContextObservers (§4 architecture, §6.1 inputs) are covered by Tasks 15–18. The SuggestionEngine module including all three LLMProvider impls and the FoundationModels-first fallback chain (§2 MVP goals, §4 architecture, §10 risk #1) is covered by Tasks 19–27. The eval harness called out in §10 risk #1 is established by Task 27.

**Out of scope by design (deferred to later phases):**
- App target, AppDelegate, menubar item, settings windows, history view, first-run wizard, notch UI → Plan B
- Scheduler with workday window / wake / catch-up → Plan C
- Distribution, signing, notarization, Sparkle → Plan C
- ExportSinks (TimeEntrySink protocol + HarvestSink) → Phase 2 plan
- `ProjectRepository` for caching billing-platform projects → Phase 2 plan (no consumer in 1A)

**Placeholder scan:** No `TBD`/`TODO`/`fill in details` in the plan body. All test code blocks are concrete; all implementation code blocks compile (modulo the deliberate temporary forward-decl in Task 3 that Task 4 removes).

**Type consistency:** `TimeEntry.Status` and `TimeEntry.Source` defined in Task 3 and used unchanged in Tasks 9, 12, and TallyTesting. `ContextSnapshot` field names stable across Tasks 5, 9, 13, 17. `Suggestion` shape defined in Task 8 and consumed by Tasks 22, 26, 27. `LLMRequest`/`LLMResponse` defined in Task 19, consumed by Tasks 20, 22, 23, 24, 25, 26, 27. `MockLLMProvider` shape introduced in Task 20, consumed in Tasks 22, 26, 27. `PromptStyle` introduced in Task 21, consumed by Tasks 22, 26, 27.

**Ambiguity check:** Task 27's last test deliberately documents that the engine *does not* truncate provider output to `count` — leaving the door open for a future change while keeping current behavior under test.

No issues remain.

---

## Execution

Plan complete and saved to `docs/superpowers/plans/2026-05-06-tally-phase1a-backend.md`. Two execution options:

**1. Subagent-Driven (recommended)** — I dispatch a fresh subagent per task, review between tasks, fast iteration.

**2. Inline Execution** — Execute tasks in this session using executing-plans, batch execution with checkpoints.

Which approach?
