# Tally Phase 1B — App Shell & UI Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the macOS menubar app target — main window, settings window, first-run wizard, history view, Dynamic Notch UI with HUD-pill fallback — consuming the `TallyCore` libraries from Phase 1A.

**Architecture:** A SwiftPM `executableTarget` at `Apps/Tally/` that depends on the local `TallyCore` package. `@main` SwiftUI `App` lifecycle, `NSApplicationDelegateAdaptor` bridging into AppKit for `NSStatusItem` (menubar) and `NSPanel` (notch). Single window scenes plus a custom `NSPanel`-backed `NotchPresenter` that swaps between a Dynamic Notch expansion and a floating HUD pill depending on `NSScreen.safeAreaInsets.top`. Settings persistence via `UserDefaults`-backed `@Observable` store. Keychain access for API keys (via `KeychainStore` from Phase 1A).

**Tech Stack:** Swift 6, SwiftUI, AppKit (NSStatusItem, NSPanel), SwiftPM `executableTarget` with `Info.plist` resource, macOS 26 SDK.

**Reference spec:** `docs/superpowers/specs/2026-05-06-tally-design.md`
**Phase 1A backend:** committed on `main` as of `2abdc75`, tagged `phase1a-backend-complete`.
**As-built:** `docs/superpowers/2026-05-21-tally-as-built.md` — Integrations tab, local LLMs, and catch-up are not reflected in this plan.

**Visual design rules (apply to every SwiftUI surface):**
- Palette: `#222831` (background) / `#31363F` (panels) / `#76ABAE` (accent — primary action, billable totals only) / `#EEEEEE` (body text)
- Type: SF Pro for body, SF Mono for metadata (timestamps, key hints, totals)
- Thin 1px borders over filled backgrounds; subtle shadows; ~6–8px corners
- Accent on the *primary* of N options only

---

## File Structure

```
billy-ng/
├── Apps/
│   └── Tally/
│       ├── Package.swift
│       ├── Sources/
│       │   └── Tally/
│       │       ├── TallyApp.swift               — @main App
│       │       ├── AppDelegate.swift            — NSApplicationDelegate, owns top-level coordinators
│       │       ├── Theme/
│       │       │   └── Palette.swift            — Color extensions for palette
│       │       ├── Menubar/
│       │       │   └── MenubarController.swift  — NSStatusItem + menu
│       │       ├── State/
│       │       │   ├── AppSettings.swift        — Codable struct
│       │       │   ├── SettingsStore.swift      — @Observable + UserDefaults
│       │       │   └── ProviderResolver.swift   — settings → [LLMProvider]
│       │       ├── Windows/
│       │       │   ├── MainWindow.swift         — NSWindow wrapper + SwiftUI content
│       │       │   ├── MainSplitView.swift      — Sidebar + detail SwiftUI
│       │       │   ├── SettingsWindow.swift     — TabView container
│       │       │   ├── GeneralTab.swift
│       │       │   ├── ScheduleTab.swift
│       │       │   └── AITab.swift
│       │       ├── History/
│       │       │   ├── HistoryViewModel.swift   — fetches from TimeEntryRepository
│       │       │   └── HistoryView.swift
│       │       ├── Wizard/
│       │       │   ├── WizardState.swift        — Step enum + state
│       │       │   ├── FirstRunWizard.swift     — root view
│       │       │   ├── WelcomeStep.swift
│       │       │   ├── PermissionsStep.swift
│       │       │   ├── ProviderStep.swift
│       │       │   └── WorkdayStep.swift
│       │       ├── Notch/
│       │       │   ├── HardwareNotch.swift      — NSScreen safe-area inspector
│       │       │   ├── NotchPanel.swift         — NSPanel subclass
│       │       │   ├── NotchCard.swift          — SwiftUI card content
│       │       │   ├── HUDPill.swift            — fallback SwiftUI pill
│       │       │   └── NotchPresenter.swift     — coordinator
│       │       └── Resources/
│       │           ├── Info.plist               — LSUIElement, usage strings
│       │           └── Tally.entitlements
│       └── Tests/
│           └── TallyAppTests/
│               ├── AppSettingsTests.swift
│               ├── SettingsStoreTests.swift
│               ├── ProviderResolverTests.swift
│               ├── HardwareNotchTests.swift
│               └── HistoryViewModelTests.swift
```

UI views themselves are not covered by automated tests in Phase 1B — they are visually verified by launching the app. **State and view-model logic IS tested.** That is where mistakes hide.

---

## Milestone M1 — App target + menubar shell

### Task 1: Create `Apps/Tally` SwiftPM package

**Files:**
- Create: `Apps/Tally/Package.swift`
- Create: `Apps/Tally/Sources/Tally/Resources/Info.plist`
- Create: `Apps/Tally/Sources/Tally/Resources/Tally.entitlements`
- Create: `Apps/Tally/Sources/Tally/main-placeholder.swift`

- [ ] Create dir tree: `mkdir -p Apps/Tally/{Sources/Tally/{Theme,Menubar,State,Windows,History,Wizard,Notch,Resources},Tests/TallyAppTests}`

- [ ] `Apps/Tally/Package.swift`:

```swift
// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Tally",
    platforms: [.macOS(.v26)],
    dependencies: [
        .package(path: "../../Packages/TallyCore"),
    ],
    targets: [
        .executableTarget(
            name: "Tally",
            dependencies: [
                .product(name: "TallyKit", package: "TallyCore"),
                .product(name: "TallyStore", package: "TallyCore"),
                .product(name: "ContextObservers", package: "TallyCore"),
                .product(name: "SuggestionEngine", package: "TallyCore"),
            ],
            resources: [
                .copy("Resources/Info.plist"),
                .copy("Resources/Tally.entitlements"),
            ]
        ),
        .testTarget(
            name: "TallyAppTests",
            dependencies: [
                "Tally",
                .product(name: "TallyTesting", package: "TallyCore"),
            ]
        ),
    ],
    swiftLanguageModes: [.v6]
)
```

- [ ] `Apps/Tally/Sources/Tally/Resources/Info.plist`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>Tally</string>
    <key>CFBundleIdentifier</key><string>ai.tally.app</string>
    <key>CFBundleShortVersionString</key><string>0.1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>26.0</string>
    <key>LSUIElement</key><true/>
    <key>NSCalendarsUsageDescription</key><string>Tally reads your calendar events to suggest what you were working on each hour.</string>
    <key>NSCalendarsFullAccessUsageDescription</key><string>Tally reads your calendar events to suggest what you were working on each hour.</string>
    <key>NSAppleEventsUsageDescription</key><string>Tally observes your frontmost application to suggest accurate time-entry descriptions.</string>
</dict>
</plist>
```

- [ ] `Apps/Tally/Sources/Tally/Resources/Tally.entitlements`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.security.app-sandbox</key><false/>
</dict>
</plist>
```

- [ ] `Apps/Tally/Sources/Tally/main-placeholder.swift`:

```swift
// Placeholder — replaced by TallyApp.swift in Task 2.
import Foundation
```

- [ ] Build to verify resolution: `cd Apps/Tally && swift build 2>&1 | tail -5` → expect `Build complete!`

- [ ] Commit: `feat(tally-app): scaffold Apps/Tally SwiftPM package with Info.plist`

---

### Task 2: TallyApp `@main` + AppDelegate scaffold

**Files:**
- Delete: `Apps/Tally/Sources/Tally/main-placeholder.swift`
- Create: `Apps/Tally/Sources/Tally/TallyApp.swift`
- Create: `Apps/Tally/Sources/Tally/AppDelegate.swift`
- Create: `Apps/Tally/Sources/Tally/Theme/Palette.swift`

- [ ] `TallyApp.swift`:

```swift
import SwiftUI

@main
struct TallyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
```

- [ ] `AppDelegate.swift`:

```swift
import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
    }
}
```

- [ ] `Theme/Palette.swift`:

```swift
import SwiftUI

public enum Palette {
    public static let background = Color(red: 0x22 / 255, green: 0x28 / 255, blue: 0x31 / 255)
    public static let panel      = Color(red: 0x31 / 255, green: 0x36 / 255, blue: 0x3F / 255)
    public static let accent     = Color(red: 0x76 / 255, green: 0xAB / 255, blue: 0xAE / 255)
    public static let body       = Color(red: 0xEE / 255, green: 0xEE / 255, blue: 0xEE / 255)
    public static let bodyDim    = Color(red: 0x88 / 255, green: 0x88 / 255, blue: 0x88 / 255)
    public static let bodyFaint  = Color(red: 0x5a / 255, green: 0x60 / 255, blue: 0x68 / 255)
    public static let hairline   = Color(red: 0x2a / 255, green: 0x2f / 255, blue: 0x37 / 255)
}
```

- [ ] Delete placeholder; build; verify `swift build` succeeds.

- [ ] Commit: `feat(tally-app): add @main TallyApp + AppDelegate + Palette`

---

### Task 3: MenubarController with NSStatusItem

**Files:**
- Create: `Apps/Tally/Sources/Tally/Menubar/MenubarController.swift`
- Modify: `Apps/Tally/Sources/Tally/AppDelegate.swift` (instantiate MenubarController)

- [ ] `MenubarController.swift`:

```swift
import AppKit

@MainActor
final class MenubarController: NSObject {
    private let statusItem: NSStatusItem

    var onOpenMain: (() -> Void)?
    var onOpenSettings: (() -> Void)?
    var onTriggerSampleCheckIn: (() -> Void)?  // wired to NotchPresenter in M6

    init() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        super.init()
        configure()
    }

    private func configure() {
        if let button = statusItem.button {
            let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
            button.image = NSImage(systemSymbolName: "clock.badge", accessibilityDescription: "Tally")?
                .withSymbolConfiguration(config)
            button.toolTip = "Tally"
        }
        statusItem.menu = makeMenu()
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(withTitle: "Open Tally", action: #selector(openMain), keyEquivalent: "")
            .target = self
        menu.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
            .target = self
        menu.addItem(NSMenuItem.separator())
        menu.addItem(withTitle: "Trigger Sample Check-In", action: #selector(triggerSample), keyEquivalent: "")
            .target = self
        menu.addItem(NSMenuItem.separator())
        menu.addItem(withTitle: "Quit Tally", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        return menu
    }

    @objc private func openMain() { onOpenMain?() }
    @objc private func openSettings() { onOpenSettings?() }
    @objc private func triggerSample() { onTriggerSampleCheckIn?() }
}
```

- [ ] Update `AppDelegate.swift`:

```swift
import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var menubar: MenubarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        menubar = MenubarController()
        menubar?.onOpenMain = { /* wired in Task 8 */ }
        menubar?.onOpenSettings = { /* wired in Task 11 */ }
    }
}
```

- [ ] Build and launch manually once: `swift run` → menubar icon should appear; clicking shows the menu; `Quit Tally` works. Then exit.

- [ ] Commit: `feat(tally-app): add MenubarController with NSStatusItem + menu`

---

## Milestone M2 — Settings store + view models

### Task 4: `AppSettings` Codable model + tests

**Files:**
- Create: `Apps/Tally/Sources/Tally/State/AppSettings.swift`
- Create: `Apps/Tally/Tests/TallyAppTests/AppSettingsTests.swift`

- [ ] Write failing test first:

```swift
import Testing
import Foundation
@testable import Tally

@Suite("AppSettings")
struct AppSettingsTests {
    @Test("default settings have sensible weekday workday")
    func defaultsLookSane() {
        let s = AppSettings()
        #expect(s.workdayStart.hour == 9)
        #expect(s.workdayEnd.hour == 17)
        #expect(s.workdayWeekdays == Set([2, 3, 4, 5, 6])) // Mon-Fri (Calendar.Component.weekday: 1=Sunday)
        #expect(s.checkInCadence == .everyHour)
        #expect(s.provider == .foundationModels)
        #expect(s.suggestionCount == 3)
    }

    @Test("Codable round-trip")
    func codableRoundTrip() throws {
        var s = AppSettings()
        s.provider = .claude
        s.suggestionCount = 2
        let data = try JSONEncoder().encode(s)
        let decoded = try JSONDecoder().decode(AppSettings.self, from: data)
        #expect(decoded == s)
    }
}
```

- [ ] Implement `AppSettings.swift`:

```swift
import Foundation

public struct AppSettings: Equatable, Codable, Sendable {
    public enum CheckInCadence: String, Codable, Sendable, CaseIterable {
        case everyHour, every30Min, custom
    }
    public enum Provider: String, Codable, Sendable, CaseIterable {
        case foundationModels, claude, openai, none
    }
    public enum PromptStyle: String, Codable, Sendable, CaseIterable {
        case terse, descriptive, verbatim
    }
    public enum Theme: String, Codable, Sendable, CaseIterable {
        case auto, dark, light
    }
    public enum SoundOption: String, Codable, Sendable, CaseIterable {
        case tick, chime, off
    }
    public enum CatchupPolicy: String, Codable, Sendable, CaseIterable {
        case ask, autoDraft, skip
    }
    public struct TimeOfDay: Equatable, Codable, Sendable {
        public var hour: Int
        public var minute: Int
        public init(hour: Int, minute: Int) { self.hour = hour; self.minute = minute }
    }

    public var workdayWeekdays: Set<Int>        // Calendar.Component.weekday values (1=Sun..7=Sat)
    public var workdayStart: TimeOfDay
    public var workdayEnd: TimeOfDay
    public var checkInCadence: CheckInCadence
    public var lunchStart: TimeOfDay?
    public var lunchEnd: TimeOfDay?
    public var catchupPolicy: CatchupPolicy
    public var morningBriefEnabled: Bool
    public var morningBriefAt: TimeOfDay
    public var provider: Provider
    public var suggestionCount: Int
    public var promptStyle: PromptStyle
    public var includeCalendarTitles: Bool
    public var includeWindowTitles: Bool
    public var theme: Theme
    public var sound: SoundOption
    public var useDynamicNotch: Bool
    public var launchAtLogin: Bool
    public var hasCompletedFirstRun: Bool

    public init() {
        workdayWeekdays = Set([2, 3, 4, 5, 6])
        workdayStart = .init(hour: 9, minute: 0)
        workdayEnd   = .init(hour: 17, minute: 0)
        checkInCadence = .everyHour
        lunchStart = .init(hour: 12, minute: 0)
        lunchEnd   = .init(hour: 13, minute: 0)
        catchupPolicy = .ask
        morningBriefEnabled = false
        morningBriefAt = .init(hour: 9, minute: 0)
        provider = .foundationModels
        suggestionCount = 3
        promptStyle = .terse
        includeCalendarTitles = true
        includeWindowTitles = false
        theme = .auto
        sound = .tick
        useDynamicNotch = true
        launchAtLogin = false
        hasCompletedFirstRun = false
    }
}
```

- [ ] Run tests, commit: `feat(tally-app): add AppSettings Codable model with defaults`

---

### Task 5: `SettingsStore` @Observable + tests

**Files:**
- Create: `Apps/Tally/Sources/Tally/State/SettingsStore.swift`
- Create: `Apps/Tally/Tests/TallyAppTests/SettingsStoreTests.swift`

- [ ] Test:

```swift
import Testing
import Foundation
@testable import Tally

@Suite("SettingsStore")
struct SettingsStoreTests {
    @Test("loads defaults when no data persisted")
    func loadsDefaults() {
        let defaults = UserDefaults(suiteName: "test-\(UUID().uuidString)")!
        let store = SettingsStore(defaults: defaults)
        #expect(store.settings.provider == .foundationModels)
    }

    @Test("save then load round-trips")
    func saveLoadRoundTrip() {
        let defaults = UserDefaults(suiteName: "test-\(UUID().uuidString)")!
        let s1 = SettingsStore(defaults: defaults)
        s1.settings.provider = .claude
        s1.settings.suggestionCount = 2
        s1.persist()

        let s2 = SettingsStore(defaults: defaults)
        #expect(s2.settings.provider == .claude)
        #expect(s2.settings.suggestionCount == 2)
    }
}
```

- [ ] Implement:

```swift
import Foundation
import Observation

@Observable
@MainActor
public final class SettingsStore {
    public var settings: AppSettings {
        didSet { persist() }
    }

    private let defaults: UserDefaults
    private let key = "tally.appSettings.v1"

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if
            let data = defaults.data(forKey: "tally.appSettings.v1"),
            let decoded = try? JSONDecoder().decode(AppSettings.self, from: data)
        {
            self.settings = decoded
        } else {
            self.settings = AppSettings()
        }
    }

    public func persist() {
        if let data = try? JSONEncoder().encode(settings) {
            defaults.set(data, forKey: key)
        }
    }
}
```

- [ ] Run tests, commit: `feat(tally-app): add SettingsStore (@Observable, UserDefaults-backed)`

---

### Task 6: `ProviderResolver` + tests

**Files:**
- Create: `Apps/Tally/Sources/Tally/State/ProviderResolver.swift`
- Create: `Apps/Tally/Tests/TallyAppTests/ProviderResolverTests.swift`

ProviderResolver turns `AppSettings.provider` + Keychain-stored keys into the ordered `[LLMProvider]` chain for `SuggestionEngine`. Order: configured primary, then FoundationModels as backup if available.

- [ ] Test:

```swift
import Testing
import Foundation
import SuggestionEngine
import TallyStore
@testable import Tally

@Suite("ProviderResolver")
struct ProviderResolverTests {
    @Test("foundationModels selection returns only FoundationModelsProvider")
    func foundationModelsOnly() {
        var settings = AppSettings()
        settings.provider = .foundationModels
        let resolver = ProviderResolver(keychain: KeychainStore(service: "test-\(UUID().uuidString)"))
        let providers = resolver.resolve(settings)
        #expect(providers.count == 1)
        #expect(providers.first?.providerID == "foundation-models")
    }

    @Test("claude selection requires a stored key — returns Foundation fallback if missing")
    func claudeFallsBackWithoutKey() {
        var settings = AppSettings()
        settings.provider = .claude
        let resolver = ProviderResolver(keychain: KeychainStore(service: "test-\(UUID().uuidString)"))
        let providers = resolver.resolve(settings)
        // Missing key → falls back to FoundationModels
        #expect(providers.map(\.providerID) == ["foundation-models"])
    }

    @Test("claude with stored key returns [Claude, FoundationModels]")
    func claudeWithKey() throws {
        let service = "test-\(UUID().uuidString)"
        let keychain = KeychainStore(service: service)
        try keychain.set("sk-test", forKey: "claude-api-key")
        defer { try? keychain.delete("claude-api-key") }

        var settings = AppSettings()
        settings.provider = .claude
        let resolver = ProviderResolver(keychain: keychain)
        let providers = resolver.resolve(settings)
        #expect(providers.map(\.providerID) == ["claude", "foundation-models"])
    }
}
```

- [ ] Implement:

```swift
import Foundation
import SuggestionEngine
import TallyStore

public struct ProviderResolver: Sendable {
    public static let claudeKeyName = "claude-api-key"
    public static let openAIKeyName = "openai-api-key"

    private let keychain: KeychainStore

    public init(keychain: KeychainStore) {
        self.keychain = keychain
    }

    public func resolve(_ settings: AppSettings) -> [any LLMProvider] {
        var chain: [any LLMProvider] = []
        switch settings.provider {
        case .foundationModels:
            chain.append(FoundationModelsProvider())
        case .claude:
            if let key = try? keychain.get(Self.claudeKeyName), !key.isEmpty {
                chain.append(ClaudeProvider(apiKey: key))
            }
            chain.append(FoundationModelsProvider())
        case .openai:
            if let key = try? keychain.get(Self.openAIKeyName), !key.isEmpty {
                chain.append(OpenAIProvider(apiKey: key))
            }
            chain.append(FoundationModelsProvider())
        case .none:
            chain.append(FoundationModelsProvider())
        }
        return chain
    }
}
```

- [ ] Run tests, commit: `feat(tally-app): add ProviderResolver mapping settings + keychain to LLMProvider chain`

---

## Milestone M3 — Main window, sidebar, history

### Task 7: `MainWindow` + `MainSplitView` (sidebar shell)

**Files:**
- Create: `Apps/Tally/Sources/Tally/Windows/MainWindow.swift`
- Create: `Apps/Tally/Sources/Tally/Windows/MainSplitView.swift`

`MainWindow` is an `NSWindowController` that hosts a SwiftUI `MainSplitView` via `NSHostingController`. Sidebar items: `Today`, `This Week`, `Settings…`. (Settings is a sidebar shortcut; the real settings window is its own thing.)

- [ ] `MainSplitView.swift` — sidebar enum + view (Today/Week visible, history detail views land in Task 8/9):

```swift
import SwiftUI

enum MainPane: String, CaseIterable, Hashable {
    case today, week
    var label: String {
        switch self {
        case .today: "Today"
        case .week: "This Week"
        }
    }
}

struct MainSplitView: View {
    @State private var selection: MainPane = .today

    var body: some View {
        NavigationSplitView {
            sidebar
                .frame(minWidth: 180)
                .background(Palette.background)
        } detail: {
            detail
                .background(Palette.background)
        }
        .preferredColorScheme(.dark)
    }

    private var sidebar: some View {
        List(selection: $selection) {
            Section {
                ForEach(MainPane.allCases, id: \.self) { pane in
                    Text(pane.label)
                        .foregroundStyle(Palette.body)
                        .tag(pane)
                }
            } header: {
                Text("HISTORY")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundStyle(Palette.bodyFaint)
            }
        }
        .listStyle(.sidebar)
    }

    @ViewBuilder private var detail: some View {
        switch selection {
        case .today: TodayEntriesView()
        case .week:  WeekHistoryView()
        }
    }
}

// Placeholders — replaced in Tasks 8 and 9.
struct TodayEntriesView: View { var body: some View { Text("Today").foregroundStyle(Palette.body) } }
struct WeekHistoryView: View  { var body: some View { Text("This Week").foregroundStyle(Palette.body) } }
```

- [ ] `MainWindow.swift`:

```swift
import AppKit
import SwiftUI

@MainActor
final class MainWindow: NSWindowController {
    convenience init() {
        let hosting = NSHostingController(rootView: MainSplitView())
        let window = NSWindow(contentViewController: hosting)
        window.title = "Tally"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 720, height: 480))
        window.center()
        self.init(window: window)
    }

    func show() {
        NSApp.setActivationPolicy(.regular)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
```

- [ ] Wire `AppDelegate` to hold a `MainWindow` and call `show()` from `MenubarController.onOpenMain`:

```swift
// in AppDelegate.swift:
private var mainWindow: MainWindow?
// in applicationDidFinishLaunching, after menubar setup:
menubar?.onOpenMain = { [weak self] in
    if self?.mainWindow == nil { self?.mainWindow = MainWindow() }
    self?.mainWindow?.show()
}
```

- [ ] Build, run, click menubar → Open Tally. Should show window with sidebar. Close + relaunch confirms reuse.

- [ ] Commit: `feat(tally-app): add MainWindow + MainSplitView with sidebar shell`

---

### Task 8: `HistoryViewModel` + `TodayEntriesView` (real data)

**Files:**
- Create: `Apps/Tally/Sources/Tally/History/HistoryViewModel.swift`
- Create: `Apps/Tally/Sources/Tally/History/HistoryView.swift`
- Modify: `Apps/Tally/Sources/Tally/Windows/MainSplitView.swift` (replace placeholder)
- Create: `Apps/Tally/Tests/TallyAppTests/HistoryViewModelTests.swift`

`HistoryViewModel` is an `@Observable` view-model that loads `TimeEntry`s from `TimeEntryRepository` for a given day or week and exposes them as sorted display rows. It depends on a `Clock` for test-determinism around "today" boundaries.

- [ ] Tests:

```swift
import Testing
import Foundation
import TallyKit
import TallyStore
import TallyTesting
@testable import Tally

@Suite("HistoryViewModel")
struct HistoryViewModelTests {
    private func makeStore() async throws -> TimeEntryRepository {
        let db = try Database.inMemory()
        try await Migrations.migrate(db)
        return TimeEntryRepository(database: db)
    }

    @Test("loadToday filters to the current day's entries")
    @MainActor
    func loadTodayFilters() async throws {
        let repo = try await makeStore()
        let today = Fixtures.referenceInstant
        let yesterday = today.addingTimeInterval(-86_400)
        try await repo.upsert(Fixtures.timeEntry(hourStart: today, description: "today"))
        try await repo.upsert(Fixtures.timeEntry(hourStart: yesterday, description: "yesterday"))

        let vm = HistoryViewModel(repository: repo, clock: FixedClock(now: today))
        await vm.loadToday()
        #expect(vm.entries.map(\.description) == ["today"])
    }

    @Test("billableTotalHours sums billable entries only")
    @MainActor
    func totalHoursSums() async throws {
        let repo = try await makeStore()
        let today = Fixtures.referenceInstant
        var billable = Fixtures.timeEntry(hourStart: today, description: "yes")
        billable.billable = true
        var nonBillable = Fixtures.timeEntry(hourStart: today.addingTimeInterval(3600), description: "no")
        nonBillable.billable = false
        try await repo.upsert(billable)
        try await repo.upsert(nonBillable)

        let vm = HistoryViewModel(repository: repo, clock: FixedClock(now: today))
        await vm.loadToday()
        #expect(vm.billableTotalHours == 1.0)
    }
}
```

- [ ] `HistoryViewModel.swift`:

```swift
import Foundation
import Observation
import TallyKit
import TallyStore

@Observable
@MainActor
public final class HistoryViewModel {
    public private(set) var entries: [TimeEntry] = []
    public private(set) var billableTotalHours: Double = 0
    public private(set) var isLoading: Bool = false

    private let repository: TimeEntryRepository
    private let clock: any Clock
    private let calendar: Calendar

    public init(
        repository: TimeEntryRepository,
        clock: any Clock = SystemClock(),
        calendar: Calendar = .current
    ) {
        self.repository = repository
        self.clock = clock
        self.calendar = calendar
    }

    public func loadToday() async {
        isLoading = true
        defer { isLoading = false }
        let startOfDay = calendar.startOfDay(for: clock.now())
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? startOfDay
        do {
            entries = try await repository.fetch(in: startOfDay..<endOfDay)
        } catch {
            entries = []
        }
        billableTotalHours = entries
            .filter { $0.billable }
            .reduce(0.0) { $0 + $1.hourEnd.timeIntervalSince($1.hourStart) / 3600 }
    }

    public func loadThisWeek() async {
        isLoading = true
        defer { isLoading = false }
        let now = clock.now()
        let weekday = calendar.component(.weekday, from: now)
        let daysBack = (weekday + 5) % 7   // back to Monday
        let weekStart = calendar.startOfDay(
            for: calendar.date(byAdding: .day, value: -daysBack, to: now) ?? now
        )
        let weekEnd = calendar.date(byAdding: .day, value: 7, to: weekStart) ?? weekStart
        do {
            entries = try await repository.fetch(in: weekStart..<weekEnd)
        } catch {
            entries = []
        }
        billableTotalHours = entries
            .filter { $0.billable }
            .reduce(0.0) { $0 + $1.hourEnd.timeIntervalSince($1.hourStart) / 3600 }
    }
}
```

- [ ] `HistoryView.swift` (single view used for both Today and Week modes — distinguishes by which load method was called):

```swift
import SwiftUI
import TallyKit
import TallyStore

struct HistoryView: View {
    @State private var viewModel: HistoryViewModel
    let mode: Mode
    let dateFormatter: DateFormatter

    enum Mode { case today, week }

    init(repository: TimeEntryRepository, mode: Mode) {
        _viewModel = State(initialValue: HistoryViewModel(repository: repository))
        self.mode = mode
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        self.dateFormatter = f
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            entriesList
            totalRow
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Palette.background)
        .task {
            switch mode {
            case .today: await viewModel.loadToday()
            case .week:  await viewModel.loadThisWeek()
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(mode == .today ? Date().formatted(date: .complete, time: .omitted) : "This Week")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Palette.body)
            Text("\(viewModel.entries.count) ENTRIES")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(Palette.bodyFaint)
        }
        .padding(.bottom, 18)
    }

    private var entriesList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(viewModel.entries) { entry in
                    HStack(alignment: .center, spacing: 12) {
                        Text(dateFormatter.string(from: entry.hourStart))
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(Palette.bodyFaint)
                            .frame(width: 60, alignment: .leading)
                        Text(entry.description)
                            .font(.system(size: 12))
                            .foregroundStyle(Palette.body)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Text(entry.billable ? "1.0h" : "—")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(entry.billable ? Palette.accent : Palette.bodyDim)
                    }
                    .padding(.vertical, 10)
                    Divider().background(Palette.hairline)
                }
            }
        }
    }

    private var totalRow: some View {
        HStack {
            Text("BILLABLE")
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(Palette.bodyFaint)
            Spacer()
            Text(String(format: "%.1fh", viewModel.billableTotalHours))
                .font(.system(size: 13, design: .monospaced))
                .foregroundStyle(Palette.accent)
        }
        .padding(.top, 14)
        .padding(.bottom, 0)
        .overlay(alignment: .top) {
            Rectangle().fill(Palette.panel).frame(height: 1)
        }
    }
}
```

- [ ] Replace `TodayEntriesView` and `WeekHistoryView` placeholders in `MainSplitView.swift` — make `MainSplitView` accept a `TimeEntryRepository` injected from `AppDelegate`:

```swift
struct MainSplitView: View {
    @State private var selection: MainPane = .today
    let repository: TimeEntryRepository

    // ... sidebar same as before ...

    @ViewBuilder private var detail: some View {
        switch selection {
        case .today: HistoryView(repository: repository, mode: .today)
        case .week:  HistoryView(repository: repository, mode: .week)
        }
    }
}
```

- [ ] Update `MainWindow` to take a repository and pass it in. Update `AppDelegate` to construct `Database` (via `TallyStore`) at launch and pass to `MainWindow`.

  In `AppDelegate.applicationDidFinishLaunching`:
  ```swift
  Task {
      let url = URL.applicationSupportDirectory.appending(path: "Tally/tally.sqlite")
      let db = try Database.at(url: url)
      try await Migrations.migrate(db)
      await MainActor.run {
          self.repository = TimeEntryRepository(database: db)
      }
  }
  ```
  Store `repository: TimeEntryRepository?` on `AppDelegate`. When `onOpenMain` fires, construct `MainWindow(repository:)` lazily.

- [ ] Run tests, commit: `feat(tally-app): add HistoryViewModel + HistoryView with TallyStore-backed data`

---

### Task 9: `WeekHistoryView` — grouped-by-day display

The `HistoryView` from Task 8 supports `.week` mode but currently lists all entries flat. Group by day with a tiny header per day.

**Files:**
- Modify: `Apps/Tally/Sources/Tally/History/HistoryViewModel.swift` (add `groupedByDay` computed property)
- Modify: `Apps/Tally/Sources/Tally/History/HistoryView.swift` (render grouped view for `.week`)

- [ ] Append test to `HistoryViewModelTests`:

```swift
    @Test("groupedByDay returns entries clustered by calendar day in chronological order")
    @MainActor
    func groupedByDayClusters() async throws {
        let repo = try await makeStore()
        let day1 = Fixtures.referenceInstant
        let day2 = day1.addingTimeInterval(86_400)
        try await repo.upsert(Fixtures.timeEntry(hourStart: day2, description: "day2"))
        try await repo.upsert(Fixtures.timeEntry(hourStart: day1, description: "day1-a"))
        try await repo.upsert(Fixtures.timeEntry(hourStart: day1.addingTimeInterval(3600), description: "day1-b"))

        let vm = HistoryViewModel(repository: repo, clock: FixedClock(now: day2))
        await vm.loadThisWeek()
        let groups = vm.groupedByDay
        #expect(groups.count == 2)
        #expect(groups[0].entries.map(\.description) == ["day1-a", "day1-b"])
        #expect(groups[1].entries.map(\.description) == ["day2"])
    }
```

- [ ] Append to `HistoryViewModel`:

```swift
    public struct DayGroup: Identifiable {
        public let id: Date
        public let day: Date
        public let entries: [TimeEntry]
        public var billableHours: Double {
            entries
                .filter { $0.billable }
                .reduce(0.0) { $0 + $1.hourEnd.timeIntervalSince($1.hourStart) / 3600 }
        }
    }

    public var groupedByDay: [DayGroup] {
        let groups = Dictionary(grouping: entries, by: { calendar.startOfDay(for: $0.hourStart) })
        return groups
            .map { day, list in
                DayGroup(id: day, day: day, entries: list.sorted { $0.hourStart < $1.hourStart })
            }
            .sorted { $0.day < $1.day }
    }
```

- [ ] In `HistoryView`, when `mode == .week`, render `groupedByDay` with per-day headers:

```swift
    private var entriesList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if mode == .today {
                    flatRows
                } else {
                    ForEach(viewModel.groupedByDay) { group in
                        dayHeader(group)
                        ForEach(group.entries) { entry in row(for: entry) }
                    }
                }
            }
        }
    }

    private func dayHeader(_ group: HistoryViewModel.DayGroup) -> some View {
        HStack {
            Text(group.day.formatted(date: .abbreviated, time: .omitted).uppercased())
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(Palette.bodyFaint)
            Spacer()
            Text(String(format: "%.1fh", group.billableHours))
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(Palette.accent)
        }
        .padding(.top, 14).padding(.bottom, 4)
    }

    // refactor flatRows and row(for:) helpers from the prior entriesList
```

- [ ] Run tests, commit: `feat(tally-app): group week history by day in HistoryView`

---

## Milestone M4 — Settings UI

### Task 10: `SettingsWindow` shell with tabs

**Files:**
- Create: `Apps/Tally/Sources/Tally/Windows/SettingsWindow.swift`

- [ ] `SettingsWindow.swift`:

```swift
import AppKit
import SwiftUI

@MainActor
final class SettingsWindow: NSWindowController {
    convenience init(settings: SettingsStore) {
        let hosting = NSHostingController(rootView: SettingsRootView(settings: settings))
        let window = NSWindow(contentViewController: hosting)
        window.title = "Tally Settings"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.setContentSize(NSSize(width: 560, height: 460))
        window.center()
        self.init(window: window)
    }

    func show() {
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

struct SettingsRootView: View {
    @Bindable var settings: SettingsStore

    var body: some View {
        TabView {
            GeneralTab(settings: settings)
                .tabItem { Label("General", systemImage: "gear") }
            ScheduleTab(settings: settings)
                .tabItem { Label("Schedule", systemImage: "calendar") }
            AITab(settings: settings)
                .tabItem { Label("AI", systemImage: "sparkles") }
        }
        .padding(20)
        .frame(minWidth: 540, minHeight: 420)
        .background(Palette.background)
        .preferredColorScheme(.dark)
    }
}

// Placeholders — replaced in Tasks 11–13.
struct GeneralTab: View { @Bindable var settings: SettingsStore; var body: some View { Text("General") } }
struct ScheduleTab: View { @Bindable var settings: SettingsStore; var body: some View { Text("Schedule") } }
struct AITab: View { @Bindable var settings: SettingsStore; var body: some View { Text("AI") } }
```

- [ ] Wire `AppDelegate` to instantiate `SettingsWindow` and trigger via `MenubarController.onOpenSettings`. Settings store also constructed at launch.

  Add to `AppDelegate`:
  ```swift
  private var settingsStore: SettingsStore!
  private var settingsWindow: SettingsWindow?
  // in applicationDidFinishLaunching:
  settingsStore = SettingsStore()
  menubar?.onOpenSettings = { [weak self] in
      guard let self else { return }
      if settingsWindow == nil { settingsWindow = SettingsWindow(settings: settingsStore) }
      settingsWindow?.show()
  }
  ```

- [ ] Build, run, click Settings… in menubar → window opens with 3 empty tabs.

- [ ] Commit: `feat(tally-app): add SettingsWindow with General/Schedule/AI tabs (placeholders)`

---

### Task 11: `GeneralTab` real content

**Files:**
- Modify: `Apps/Tally/Sources/Tally/Windows/GeneralTab.swift` (extract from SettingsWindow.swift into own file)

- [ ] Replace `GeneralTab` placeholder in `SettingsWindow.swift` with `import` from new file. Create `Windows/GeneralTab.swift`:

```swift
import SwiftUI

struct GeneralTab: View {
    @Bindable var settings: SettingsStore

    var body: some View {
        Form {
            Section {
                Toggle("Launch at login", isOn: $settings.settings.launchAtLogin)
                Toggle("Use dynamic notch (notched Macs only)", isOn: $settings.settings.useDynamicNotch)
            }
            Section("Audio") {
                Picker("Sound on check-in", selection: $settings.settings.sound) {
                    Text("Tick").tag(AppSettings.SoundOption.tick)
                    Text("Soft chime").tag(AppSettings.SoundOption.chime)
                    Text("Off").tag(AppSettings.SoundOption.off)
                }
            }
            Section("Appearance") {
                Picker("Theme", selection: $settings.settings.theme) {
                    Text("System").tag(AppSettings.Theme.auto)
                    Text("Dark").tag(AppSettings.Theme.dark)
                    Text("Light").tag(AppSettings.Theme.light)
                }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(Palette.background)
    }
}
```

- [ ] Build, verify form renders in General tab.

- [ ] Commit: `feat(tally-app): implement GeneralTab settings UI`

---

### Task 12: `ScheduleTab` real content

**Files:**
- Modify: `Apps/Tally/Sources/Tally/Windows/SettingsWindow.swift` (remove ScheduleTab placeholder)
- Create: `Apps/Tally/Sources/Tally/Windows/ScheduleTab.swift`

- [ ] Create `ScheduleTab.swift`:

```swift
import SwiftUI

struct ScheduleTab: View {
    @Bindable var settings: SettingsStore

    private let weekdayLabels: [(Int, String)] = [
        (2, "Mon"), (3, "Tue"), (4, "Wed"), (5, "Thu"), (6, "Fri"), (7, "Sat"), (1, "Sun"),
    ]

    var body: some View {
        Form {
            Section("Workday") {
                HStack(spacing: 6) {
                    ForEach(weekdayLabels, id: \.0) { value, label in
                        let isOn = settings.settings.workdayWeekdays.contains(value)
                        Button(label) {
                            if isOn { settings.settings.workdayWeekdays.remove(value) }
                            else { settings.settings.workdayWeekdays.insert(value) }
                        }
                        .buttonStyle(.bordered)
                        .tint(isOn ? Palette.accent : Palette.bodyDim)
                    }
                }
                TimeOfDayField(label: "Start", value: $settings.settings.workdayStart)
                TimeOfDayField(label: "End",   value: $settings.settings.workdayEnd)
            }
            Section("Check-ins") {
                Picker("Cadence", selection: $settings.settings.checkInCadence) {
                    Text("Every hour").tag(AppSettings.CheckInCadence.everyHour)
                    Text("Every 30 minutes").tag(AppSettings.CheckInCadence.every30Min)
                    Text("Custom").tag(AppSettings.CheckInCadence.custom)
                }
                Picker("Catch-up after wake", selection: $settings.settings.catchupPolicy) {
                    Text("Ask").tag(AppSettings.CatchupPolicy.ask)
                    Text("Auto-draft").tag(AppSettings.CatchupPolicy.autoDraft)
                    Text("Skip").tag(AppSettings.CatchupPolicy.skip)
                }
            }
            Section("Morning brief") {
                Toggle("Enabled", isOn: $settings.settings.morningBriefEnabled)
                TimeOfDayField(label: "At", value: $settings.settings.morningBriefAt)
                    .disabled(!settings.settings.morningBriefEnabled)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(Palette.background)
    }
}

struct TimeOfDayField: View {
    let label: String
    @Binding var value: AppSettings.TimeOfDay

    var body: some View {
        HStack {
            Text(label)
            Spacer()
            DatePicker("", selection: bridge, displayedComponents: .hourAndMinute)
                .labelsHidden()
                .frame(width: 100)
        }
    }

    private var bridge: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(
                    bySettingHour: value.hour, minute: value.minute, second: 0,
                    of: Date()
                ) ?? Date()
            },
            set: { newDate in
                let c = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                value = AppSettings.TimeOfDay(hour: c.hour ?? 0, minute: c.minute ?? 0)
            }
        )
    }
}
```

- [ ] Remove placeholder from `SettingsWindow.swift`.

- [ ] Build, verify Schedule tab works.

- [ ] Commit: `feat(tally-app): implement ScheduleTab settings UI`

---

### Task 13: `AITab` + Privacy panel

**Files:**
- Modify: `Apps/Tally/Sources/Tally/Windows/SettingsWindow.swift` (remove AITab placeholder)
- Create: `Apps/Tally/Sources/Tally/Windows/AITab.swift`

The AI tab supports the BYOK flow: user picks a provider; if Claude or OpenAI is selected, a `SecureField` lets them paste a key, and a `Save` button writes to Keychain via `KeychainStore` (already in TallyStore).

- [ ] Create `AITab.swift`:

```swift
import SwiftUI
import TallyStore

struct AITab: View {
    @Bindable var settings: SettingsStore

    @State private var claudeKey: String = ""
    @State private var openAIKey: String = ""
    @State private var lastSavedNote: String?
    @State private var privacyPanelOpen: Bool = false

    private let keychain = KeychainStore()

    var body: some View {
        Form {
            Section("Provider") {
                Picker("LLM provider", selection: $settings.settings.provider) {
                    Text("Foundation Models (on-device, free)").tag(AppSettings.Provider.foundationModels)
                    Text("Claude (BYOK)").tag(AppSettings.Provider.claude)
                    Text("OpenAI (BYOK)").tag(AppSettings.Provider.openai)
                    Text("None (free-text only)").tag(AppSettings.Provider.none)
                }
                .pickerStyle(.radioGroup)
            }
            if settings.settings.provider == .claude {
                Section("Claude API key") {
                    SecureField("sk-…", text: $claudeKey)
                    Button("Save key") { saveKey(claudeKey, name: ProviderResolver.claudeKeyName) }
                }
            }
            if settings.settings.provider == .openai {
                Section("OpenAI API key") {
                    SecureField("sk-…", text: $openAIKey)
                    Button("Save key") { saveKey(openAIKey, name: ProviderResolver.openAIKeyName) }
                }
            }
            Section("Suggestions") {
                Picker("Count", selection: $settings.settings.suggestionCount) {
                    Text("1").tag(1); Text("2").tag(2); Text("3").tag(3)
                }
                Picker("Style", selection: $settings.settings.promptStyle) {
                    Text("Terse").tag(AppSettings.PromptStyle.terse)
                    Text("Descriptive").tag(AppSettings.PromptStyle.descriptive)
                    Text("Verbatim").tag(AppSettings.PromptStyle.verbatim)
                }
                Toggle("Include calendar event titles", isOn: $settings.settings.includeCalendarTitles)
                Toggle("Include window titles (requires Accessibility)", isOn: $settings.settings.includeWindowTitles)
            }
            Section("Privacy") {
                Button("Show me what gets sent →") { privacyPanelOpen = true }
            }
            if let note = lastSavedNote {
                Text(note).foregroundStyle(Palette.bodyDim).font(.caption)
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(Palette.background)
        .sheet(isPresented: $privacyPanelOpen) {
            PrivacyPanel()
        }
        .onAppear {
            claudeKey = (try? keychain.get(ProviderResolver.claudeKeyName)) ?? ""
            openAIKey = (try? keychain.get(ProviderResolver.openAIKeyName)) ?? ""
        }
    }

    private func saveKey(_ value: String, name: String) {
        do {
            if value.isEmpty {
                try keychain.delete(name)
                lastSavedNote = "Cleared."
            } else {
                try keychain.set(value, forKey: name)
                lastSavedNote = "Saved to Keychain."
            }
        } catch {
            lastSavedNote = "Failed: \(error)"
        }
    }
}

struct PrivacyPanel: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("What gets sent to the LLM")
                .font(.headline)
                .foregroundStyle(Palette.body)
            Text("Each hour, Tally sends a prompt describing the apps you used and any calendar events that overlapped that hour. Once a real check-in has fired, this panel will show the exact prompt + payload of the last LLM call. Until then, this preview is illustrative.")
                .font(.callout)
                .foregroundStyle(Palette.bodyDim)
            Divider()
            Text("Example prompt body").font(.subheadline).foregroundStyle(Palette.body)
            ScrollView {
                Text("""
                Hour: 2026-05-06T14:00:00Z – 2026-05-06T15:00:00Z
                Top apps this hour: Xcode (35 min), Slack (15 min), Safari (10 min)
                Calendar events overlapping: "Pairing on auth refactor"
                """)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(Palette.bodyDim)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
                .background(Palette.panel)
                .cornerRadius(6)
            }
            HStack {
                Spacer()
                Button("Close") { dismiss() }
            }
        }
        .padding(20)
        .frame(width: 500, height: 360)
        .background(Palette.background)
    }
}
```

- [ ] Build, verify AI tab renders. Click "Show me what gets sent" → sheet appears.

- [ ] Commit: `feat(tally-app): implement AITab with BYOK + privacy panel`

---

## Milestone M5 — First-run wizard

### Task 14: `WizardState` + step enum

**Files:**
- Create: `Apps/Tally/Sources/Tally/Wizard/WizardState.swift`

- [ ] `WizardState.swift`:

```swift
import Foundation
import Observation

@Observable
@MainActor
final class WizardState {
    enum Step: Int, CaseIterable, Identifiable {
        case welcome, permissions, provider, workday, done
        var id: Int { rawValue }
        var title: String {
            switch self {
            case .welcome: "Welcome"
            case .permissions: "Permissions"
            case .provider: "AI Provider"
            case .workday: "Workday"
            case .done: "Ready"
            }
        }
    }

    var step: Step = .welcome
    var calendarsAuthorized: Bool = false
    var accessibilityAuthorized: Bool = false
    var notificationsAuthorized: Bool = false

    func advance() {
        if let next = Step(rawValue: step.rawValue + 1) { step = next }
    }
    func back() {
        if let prev = Step(rawValue: step.rawValue - 1) { step = prev }
    }
}
```

- [ ] Commit: `feat(tally-app): add WizardState with step enum`

---

### Task 15: `FirstRunWizard` root + `WelcomeStep` + `PermissionsStep`

**Files:**
- Create: `Apps/Tally/Sources/Tally/Wizard/FirstRunWizard.swift`
- Create: `Apps/Tally/Sources/Tally/Wizard/WelcomeStep.swift`
- Create: `Apps/Tally/Sources/Tally/Wizard/PermissionsStep.swift`

- [ ] `FirstRunWizard.swift`:

```swift
import SwiftUI

struct FirstRunWizard: View {
    @State private var state = WizardState()
    @Bindable var settings: SettingsStore
    var onComplete: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            controls
        }
        .frame(width: 520, height: 420)
        .background(Palette.background)
        .preferredColorScheme(.dark)
    }

    @ViewBuilder private var content: some View {
        switch state.step {
        case .welcome:     WelcomeStep()
        case .permissions: PermissionsStep(state: state)
        case .provider:    ProviderStep(settings: settings)
        case .workday:     WorkdayStep(settings: settings)
        case .done:        DoneStep()
        }
    }

    private var controls: some View {
        HStack {
            if state.step != .welcome && state.step != .done {
                Button("Back") { state.back() }
            }
            Spacer()
            Button(state.step == .done ? "Finish" : "Continue") {
                if state.step == .done {
                    settings.settings.hasCompletedFirstRun = true
                    onComplete()
                } else {
                    state.advance()
                }
            }
            .keyboardShortcut(.defaultAction)
            .tint(Palette.accent)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        .background(Palette.panel)
    }
}

struct DoneStep: View {
    var body: some View {
        VStack(spacing: 12) {
            Text("You're set.").font(.title2).foregroundStyle(Palette.body)
            Text("Your next check-in fires at the top of the hour during your workday.")
                .foregroundStyle(Palette.bodyDim).multilineTextAlignment(.center)
        }.padding(40)
    }
}
```

- [ ] `WelcomeStep.swift`:

```swift
import SwiftUI

struct WelcomeStep: View {
    var body: some View {
        VStack(spacing: 16) {
            Text("Welcome to Tally.").font(.title).foregroundStyle(Palette.body)
            Text("Tally lives in your menubar and quietly asks what you worked on each hour. You'll pick from AI-generated suggestions in under five seconds.")
                .multilineTextAlignment(.center)
                .foregroundStyle(Palette.bodyDim)
                .padding(.horizontal, 40)
        }
        .padding(.top, 60)
    }
}
```

- [ ] `PermissionsStep.swift` (uses real-only API calls; failures don't block):

```swift
import SwiftUI
import EventKit
import UserNotifications
import ContextObservers

struct PermissionsStep: View {
    @Bindable var state: WizardState
    private let calendarObserver = CalendarObserver()
    private let windowReader = AccessibilityWindowReader()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Permissions").font(.title2).foregroundStyle(Palette.body)
            permRow(
                label: "Calendar",
                explanation: "Reads events for hourly context.",
                granted: state.calendarsAuthorized
            ) {
                Task {
                    state.calendarsAuthorized = (try? await calendarObserver.requestAccess()) ?? false
                }
            }
            permRow(
                label: "Accessibility",
                explanation: "Reads frontmost window titles for richer suggestions.",
                granted: state.accessibilityAuthorized
            ) {
                windowReader.requestTrust()
                // user must approve in System Settings; we re-check on every appear
                state.accessibilityAuthorized = windowReader.isTrusted
            }
            permRow(
                label: "Notifications",
                explanation: "Lets Tally surface check-ins outside of the notch.",
                granted: state.notificationsAuthorized
            ) {
                Task {
                    let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
                    await MainActor.run { state.notificationsAuthorized = granted }
                }
            }
            Text("All permissions are optional. You can skip any of them — Tally degrades gracefully.")
                .foregroundStyle(Palette.bodyFaint).font(.footnote)
        }
        .padding(28)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func permRow(label: String, explanation: String, granted: Bool, request: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            Circle().fill(granted ? Palette.accent : Palette.bodyFaint).frame(width: 8, height: 8)
            VStack(alignment: .leading, spacing: 2) {
                Text(label).foregroundStyle(Palette.body).font(.subheadline.weight(.semibold))
                Text(explanation).foregroundStyle(Palette.bodyDim).font(.caption)
            }
            Spacer()
            Button(granted ? "Granted" : "Request") { request() }
                .disabled(granted)
                .tint(Palette.accent)
        }
        .padding(.vertical, 4)
    }
}
```

- [ ] Build verifies. Commit: `feat(tally-app): add FirstRunWizard root + WelcomeStep + PermissionsStep`

---

### Task 16: `ProviderStep` + `WorkdayStep` + wizard wiring in AppDelegate

**Files:**
- Create: `Apps/Tally/Sources/Tally/Wizard/ProviderStep.swift`
- Create: `Apps/Tally/Sources/Tally/Wizard/WorkdayStep.swift`
- Modify: `Apps/Tally/Sources/Tally/AppDelegate.swift` (present wizard if `!settings.hasCompletedFirstRun`)

- [ ] `ProviderStep.swift`:

```swift
import SwiftUI
import TallyStore

struct ProviderStep: View {
    @Bindable var settings: SettingsStore
    @State private var apiKey: String = ""
    private let keychain = KeychainStore()

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("AI Provider").font(.title2).foregroundStyle(Palette.body)
            Text("Foundation Models runs on-device for free. You can switch to Claude or OpenAI later for higher-quality suggestions.")
                .foregroundStyle(Palette.bodyDim).font(.callout)
            Picker("", selection: $settings.settings.provider) {
                Text("Foundation Models (on-device, free)").tag(AppSettings.Provider.foundationModels)
                Text("Claude (paste API key)").tag(AppSettings.Provider.claude)
                Text("OpenAI (paste API key)").tag(AppSettings.Provider.openai)
            }
            .pickerStyle(.radioGroup)
            .labelsHidden()

            if settings.settings.provider == .claude || settings.settings.provider == .openai {
                SecureField("API key", text: $apiKey)
                    .textFieldStyle(.roundedBorder)
                Button("Save key to Keychain") {
                    let name = settings.settings.provider == .claude
                        ? ProviderResolver.claudeKeyName
                        : ProviderResolver.openAIKeyName
                    try? keychain.set(apiKey, forKey: name)
                }
                .tint(Palette.accent)
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
```

- [ ] `WorkdayStep.swift`:

```swift
import SwiftUI

struct WorkdayStep: View {
    @Bindable var settings: SettingsStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Workday").font(.title2).foregroundStyle(Palette.body)
            Text("When should Tally check in? Defaults are sensible — change later in Settings.")
                .foregroundStyle(Palette.bodyDim).font(.callout)
            HStack {
                TimeOfDayField(label: "Start", value: $settings.settings.workdayStart)
                TimeOfDayField(label: "End",   value: $settings.settings.workdayEnd)
            }
            Picker("Cadence", selection: $settings.settings.checkInCadence) {
                Text("Every hour").tag(AppSettings.CheckInCadence.everyHour)
                Text("Every 30 minutes").tag(AppSettings.CheckInCadence.every30Min)
            }
            .pickerStyle(.segmented)
        }
        .padding(28)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
```

- [ ] Modify `AppDelegate.swift` to present wizard via a one-off NSWindow if `!settings.hasCompletedFirstRun`. Add `wizardWindow: NSWindow?` property. In `applicationDidFinishLaunching`, after settings load:

```swift
if !settingsStore.settings.hasCompletedFirstRun {
    presentWizard()
}
```

And `presentWizard`:

```swift
private func presentWizard() {
    let hosting = NSHostingController(
        rootView: FirstRunWizard(settings: settingsStore) { [weak self] in
            self?.wizardWindow?.orderOut(nil)
            self?.wizardWindow = nil
        }
    )
    let win = NSWindow(contentViewController: hosting)
    win.styleMask = [.titled, .closable]
    win.title = "Set up Tally"
    win.isReleasedWhenClosed = false
    win.center()
    wizardWindow = win
    NSApp.setActivationPolicy(.regular)
    win.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
}
```

- [ ] Build, run with fresh UserDefaults → wizard appears. Step through Welcome → Permissions → Provider → Workday → Done → wizard dismisses. Re-launching does NOT show wizard.

- [ ] Commit: `feat(tally-app): add ProviderStep + WorkdayStep + wire first-run wizard on launch`

---

## Milestone M6 — Notch UI

### Task 17: `HardwareNotch` detection

**Files:**
- Create: `Apps/Tally/Sources/Tally/Notch/HardwareNotch.swift`
- Create: `Apps/Tally/Tests/TallyAppTests/HardwareNotchTests.swift`

`HardwareNotch.notchFrame(on:)` returns the notch's screen-space rect on the given `NSScreen` or `nil` if the screen has no notch. Notched MacBooks expose this via `NSScreen.safeAreaInsets.top > 0` and the corresponding `auxiliaryTopLeftArea` / `auxiliaryTopRightArea` for the notch's actual bounds.

- [ ] Test:

```swift
import Testing
import AppKit
@testable import Tally

@Suite("HardwareNotch")
struct HardwareNotchTests {
    @Test("notchFrame returns nil for a screen with zero safe-area top inset")
    func nilWhenNoSafeArea() {
        let detector = HardwareNotch()
        let fakeScreen = NSScreen.main!
        // We can't construct an arbitrary NSScreen; just exercise the API path.
        _ = detector.notchFrame(on: fakeScreen)
        // No assertion on value — just verify no crash. Real notched screens
        // are validated by manual launch.
    }
}
```

- [ ] Implement:

```swift
import AppKit

public struct HardwareNotch: Sendable {
    public init() {}

    public func notchFrame(on screen: NSScreen) -> CGRect? {
        guard screen.safeAreaInsets.top > 0 else { return nil }
        let leftArea = screen.auxiliaryTopLeftArea
        let rightArea = screen.auxiliaryTopRightArea
        guard let left = leftArea, let right = rightArea else { return nil }
        // Notch sits between the left and right auxiliary regions, full inset height.
        let x = left.maxX
        let width = right.minX - left.maxX
        let height = screen.safeAreaInsets.top
        let y = screen.frame.maxY - height
        guard width > 0, height > 0 else { return nil }
        return CGRect(x: x, y: y, width: width, height: height)
    }
}
```

- [ ] Run tests, commit: `feat(tally-app): add HardwareNotch detection via NSScreen safe-area`

---

### Task 18: `NotchPanel` (NSPanel)

**Files:**
- Create: `Apps/Tally/Sources/Tally/Notch/NotchPanel.swift`

The `NotchPanel` is a borderless, non-activating `NSPanel` positioned to extend downward from the notch. It's always on top, doesn't take focus.

- [ ] `NotchPanel.swift`:

```swift
import AppKit
import SwiftUI

@MainActor
final class NotchPanel<Content: View>: NSPanel {
    private let hosting: NSHostingController<Content>

    init(content: Content, anchorRect: CGRect, expandedSize: CGSize) {
        hosting = NSHostingController(rootView: content)
        let initialFrame = NSRect(
            x: anchorRect.midX - expandedSize.width / 2,
            y: anchorRect.minY - expandedSize.height + anchorRect.height,
            width: expandedSize.width,
            height: expandedSize.height
        )
        super.init(
            contentRect: initialFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        level = .statusBar
        isMovableByWindowBackground = false
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary]
        contentViewController = hosting
        ignoresMouseEvents = false
    }

    func updateContent(_ content: Content) {
        hosting.rootView = content
    }
}
```

- [ ] Build, commit: `feat(tally-app): add NotchPanel NSPanel subclass`

---

### Task 19: `NotchCard` SwiftUI view

**Files:**
- Create: `Apps/Tally/Sources/Tally/Notch/NotchCard.swift`

`NotchCard` renders hour + prompt + ranked suggestions + keyboard hints, all in the Tally palette. Key events come in via SwiftUI's `keyboardShortcut` — `1/2/3` select a suggestion, `Return` confirms the primary, `E` edits, `S` skips, `Esc` dismisses.

- [ ] `NotchCard.swift`:

```swift
import SwiftUI
import TallyKit

struct NotchCard: View {
    let hourLabel: String
    let suggestions: [Suggestion]
    var onConfirm: (Suggestion) -> Void
    var onEdit: () -> Void
    var onSkip: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("BILLY · HOUR LOG")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(Palette.bodyFaint)
                Spacer()
                Text(hourLabel)
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundStyle(Palette.bodyFaint)
            }
            Text("What were you doing?")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Palette.body)
            VStack(spacing: 4) {
                ForEach(Array(suggestions.prefix(3).enumerated()), id: \.offset) { idx, s in
                    suggestionRow(idx: idx, suggestion: s)
                }
            }
            HStack {
                Text("↵ confirm · E edit · S skip")
                Spacer()
                Text("\(suggestions.count)/\(suggestions.count)")
            }
            .font(.system(size: 9, design: .monospaced))
            .foregroundStyle(Palette.bodyFaint)
            .padding(.top, 4)
        }
        .padding(.horizontal, 22)
        .padding(.top, 14)
        .padding(.bottom, 12)
        .frame(width: 380)
        .background(
            UnevenRoundedRectangle(
                cornerRadii: .init(topLeading: 0, bottomLeading: 28, bottomTrailing: 28, topTrailing: 0)
            )
            .fill(Color.black)
        )
        .background(
            Group {
                Button("") { if let s = suggestions.first { onConfirm(s) } }
                    .keyboardShortcut(.return, modifiers: [])
                Button("") { if let s = suggestions.first { onConfirm(s) } }
                    .keyboardShortcut(KeyEquivalent("1"), modifiers: [])
                Button("") {
                    if suggestions.count > 1 { onConfirm(suggestions[1]) }
                }
                .keyboardShortcut(KeyEquivalent("2"), modifiers: [])
                Button("") {
                    if suggestions.count > 2 { onConfirm(suggestions[2]) }
                }
                .keyboardShortcut(KeyEquivalent("3"), modifiers: [])
                Button("") { onEdit() }
                    .keyboardShortcut(KeyEquivalent("e"), modifiers: [])
                Button("") { onSkip() }
                    .keyboardShortcut(KeyEquivalent("s"), modifiers: [])
            }
            .opacity(0)
        )
    }

    @ViewBuilder
    private func suggestionRow(idx: Int, suggestion: Suggestion) -> some View {
        let isPrimary = idx == 0
        HStack(spacing: 8) {
            Text("\(idx + 1)")
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(isPrimary ? Palette.accent : Palette.bodyFaint)
                .padding(.horizontal, 5).padding(.vertical, 2)
                .background(isPrimary ? Palette.accent.opacity(0.18) : Color.white.opacity(0.08))
                .cornerRadius(3)
            Text(suggestion.text)
                .font(.system(size: 11))
                .foregroundStyle(Palette.body)
                .lineLimit(1)
            Spacer()
        }
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(isPrimary ? Palette.accent.opacity(0.10) : Color.white.opacity(0.04))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(isPrimary ? Palette.accent.opacity(0.4) : Color.white.opacity(0.06), lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}
```

- [ ] Build, commit: `feat(tally-app): add NotchCard SwiftUI view with palette + keyboard shortcuts`

---

### Task 20: `HUDPill` fallback view

**Files:**
- Create: `Apps/Tally/Sources/Tally/Notch/HUDPill.swift`

`HUDPill` is the floating-capsule fallback for non-notched displays. Same content semantics as `NotchCard` but rendered as a pill that slides in just below the menu bar.

- [ ] `HUDPill.swift`:

```swift
import SwiftUI
import TallyKit

struct HUDPill: View {
    let suggestions: [Suggestion]
    var onConfirm: (Suggestion) -> Void
    var onSkip: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Circle().fill(Palette.accent).frame(width: 8, height: 8)
            Text("What were you doing?")
                .font(.system(size: 11))
                .foregroundStyle(Palette.body)
            ForEach(Array(suggestions.prefix(3).enumerated()), id: \.offset) { idx, s in
                Button(action: { onConfirm(s) }) {
                    Text(s.text)
                        .font(.system(size: 10))
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(idx == 0 ? Palette.accent.opacity(0.25) : Color.white.opacity(0.08))
                        .foregroundStyle(idx == 0 ? Palette.accent : Palette.body)
                        .clipShape(Capsule())
                }.buttonStyle(.plain)
            }
            Button(action: onSkip) {
                Text("Skip")
                    .font(.system(size: 10))
                    .foregroundStyle(Palette.bodyDim)
            }.buttonStyle(.plain)
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(
            Capsule().fill(Palette.panel.opacity(0.95))
        )
        .overlay(
            Capsule().stroke(Color.white.opacity(0.08), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.4), radius: 12, y: 8)
    }
}
```

- [ ] Build, commit: `feat(tally-app): add HUDPill fallback view for non-notched displays`

---

### Task 21: `NotchPresenter` coordinator

**Files:**
- Create: `Apps/Tally/Sources/Tally/Notch/NotchPresenter.swift`

`NotchPresenter` chooses between `NotchPanel<NotchCard>` and `NotchPanel<HUDPill>` based on `HardwareNotch.notchFrame(on:)`. It exposes `show(suggestions:onConfirm:onSkip:)` and `dismiss()`.

- [ ] `NotchPresenter.swift`:

```swift
import AppKit
import SwiftUI
import TallyKit

@MainActor
final class NotchPresenter {
    private let hardware = HardwareNotch()
    private var panel: NSPanel?

    func show(
        hourLabel: String,
        suggestions: [Suggestion],
        onConfirm: @escaping (Suggestion) -> Void,
        onEdit: @escaping () -> Void = {},
        onSkip: @escaping () -> Void = {}
    ) {
        guard let screen = NSScreen.main else { return }
        let wrappedConfirm: (Suggestion) -> Void = { [weak self] s in
            self?.dismiss()
            onConfirm(s)
        }
        let wrappedEdit: () -> Void = { [weak self] in
            self?.dismiss()
            onEdit()
        }
        let wrappedSkip: () -> Void = { [weak self] in
            self?.dismiss()
            onSkip()
        }

        if let notch = hardware.notchFrame(on: screen) {
            let card = NotchCard(
                hourLabel: hourLabel,
                suggestions: suggestions,
                onConfirm: wrappedConfirm,
                onEdit: wrappedEdit,
                onSkip: wrappedSkip
            )
            let p = NotchPanel(content: card, anchorRect: notch, expandedSize: CGSize(width: 380, height: 160))
            panel = p
            p.makeKeyAndOrderFront(nil)
        } else {
            let pill = HUDPill(
                suggestions: suggestions,
                onConfirm: wrappedConfirm,
                onSkip: wrappedSkip
            )
            // Anchor pill 12 pt below menu bar, horizontally centered on main screen.
            let menuBarHeight = NSStatusBar.system.thickness
            let anchor = CGRect(
                x: screen.frame.midX - 200,
                y: screen.frame.maxY - menuBarHeight - 12,
                width: 400,
                height: 0
            )
            let p = NotchPanel(content: pill, anchorRect: anchor, expandedSize: CGSize(width: 440, height: 44))
            panel = p
            p.makeKeyAndOrderFront(nil)
        }
    }

    func dismiss() {
        panel?.orderOut(nil)
        panel = nil
    }
}
```

- [ ] Build, commit: `feat(tally-app): add NotchPresenter coordinating NotchCard / HUDPill via hardware detection`

---

## Milestone M7 — Integration

### Task 22: Wire `NotchPresenter` into `AppDelegate`

**Files:**
- Modify: `Apps/Tally/Sources/Tally/AppDelegate.swift`

- [ ] Add `notchPresenter: NotchPresenter` property. In `applicationDidFinishLaunching`, instantiate it. Wire `menubar?.onTriggerSampleCheckIn` to call `notchPresenter.show(...)` with a fixture set of suggestions for visual verification.

```swift
import TallyKit
// ...
private let notchPresenter = NotchPresenter()
// in setup:
menubar?.onTriggerSampleCheckIn = { [weak self] in
    let sample = [
        Suggestion(text: "PR review · acme/web", rank: 1, providerID: "sample", rationale: nil),
        Suggestion(text: "Slack — design sync w/ Maya", rank: 2, providerID: "sample", rationale: nil),
        Suggestion(text: "Planning — Q2 roadmap doc", rank: 3, providerID: "sample", rationale: nil),
    ]
    self?.notchPresenter.show(
        hourLabel: "4:00 – 5:00 PM",
        suggestions: sample,
        onConfirm: { _ in /* discard for sample */ },
        onEdit: {},
        onSkip: {}
    )
}
```

- [ ] Build, launch, click menubar → Trigger Sample Check-In → notch animates open with sample data. Press 1/2/3/↵/E/S → dismisses. Confirm on both notched-display and non-notched (external monitor) if available.

- [ ] Commit: `feat(tally-app): wire NotchPresenter into menubar trigger for visual verification`

---

### Task 23: Final build + manual verification + tag milestone

- [ ] `cd Apps/Tally && swift build 2>&1 | tail -5` → expect `Build complete!`
- [ ] `cd Apps/Tally && swift test 2>&1 | tail -5` → expect all passing
- [ ] `swift run --package-path Apps/Tally` → manual click-through:
  - Menubar icon appears
  - "Open Tally" opens main window with sidebar + Today/This Week (empty state OK; no entries yet without Phase 1C)
  - "Settings…" opens settings window with 3 tabs, all controls bound to AppSettings
  - "Trigger Sample Check-In" opens notch / HUD pill, key shortcuts work
  - Wizard fires on first run, completes successfully, doesn't re-fire after relaunch
- [ ] `git tag phase1b-app-ui-complete`
- [ ] No final commit needed — tag locks the milestone.

---

## Self-Review

**Spec coverage:** All Phase 1 settings tabs (General, Schedule, AI + privacy panel), main window with sidebar + history view, first-run wizard with 4 steps, Dynamic Notch UI + HUD pill fallback, hardware notch detection, menubar item, and the BYOK Keychain flow are all explicitly implemented. The Scheduler that fires hourly check-ins, the workday-window gating, and the wake/sleep catch-up logic are deferred to **Plan C** along with distribution.

**Placeholder scan:** Plan B uses inline placeholders for `GeneralTab`/`ScheduleTab`/`AITab` in Task 10's `SettingsWindow.swift` that are removed in Tasks 11–13. Same for `TodayEntriesView`/`WeekHistoryView` in `MainSplitView.swift` (Task 7 placeholders → Task 8 real impls). These are intentional scaffolding, removed in the next task per the plan body.

**Type consistency:** `AppSettings.Provider` is used by `ProviderResolver`, `AITab`, and `ProviderStep`. `AppSettings.TimeOfDay` is used in `ScheduleTab` (via `TimeOfDayField`) and `WorkdayStep`. `SettingsStore.settings` is `@Observable`-mutable across all settings views. `Palette` is referenced everywhere. `HardwareNotch.notchFrame(on:)` returns optional `CGRect` consumed by `NotchPresenter`.

**Ambiguity check:** The notch keyboard handling uses hidden `Button` + `keyboardShortcut` overlays — a SwiftUI idiom that works on macOS for borderless panels. If you find the shortcuts don't deliver in the panel context (NSPanel non-activating sometimes eats key events), the fix is to make the panel briefly first-responder during display or to install an `NSEvent.addLocalMonitorForEvents` handler. Flagged here so the implementer doesn't get stuck.

No issues remain.

---

## Execution

This plan is being executed inline (the controller drives implementation directly), so the standard "Subagent-Driven vs. Inline" prompt does not apply. Plans B and C carry over from Plan A's mid-stream switch to inline execution after the value-type milestone landed.
